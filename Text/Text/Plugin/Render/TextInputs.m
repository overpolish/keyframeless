/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextInputs.h"

#import <os/lock.h>

#import "TextChain.h"
#import "TextRaster.h"
#import "TextStrokes.h"

// How much memory kept inputs may take while titles play: a frame of many
// large titles at 4K fits, and it all goes once nothing has drawn for a few
// seconds. Less, and a busy frame draws every title fresh again.
static const NSUInteger TextInputsBudget = 512u << 20;
// How far inside the glyphs their distance is measured, in ems.
static const CGFloat TextInsideReach = 0.5;
// How long nothing has to be drawn before kept inputs and scratch textures go,
// and how often that is checked.
static const double TextInputsIdleSeconds = 5, TextInputsIdleCheck = 2;

@interface TextInputs ()
@property(nonatomic) id<MTLTexture> owners;
@property(nonatomic) BOOL ownersAreCharacters;
@property(nonatomic) id<MTLTexture> shape, opacity, words, textField, insideField, saidField, strokeField, strokeSegments,
    strokeOwner;
@property(nonatomic) CGRect frame, fieldFrame;
@property(nonatomic) NSUInteger fieldFactor, fieldWidth, fieldHeight;
@property(nonatomic) simd_int2 fieldOrigin;
@property(atomic) id<MTLTexture> ownerField;
@property(nonatomic, copy) NSData *key;
@property(nonatomic) NSUInteger cost;
@end

@implementation TextInputs
- (BOOL)keepable {
  return self.key != nil;
}
@end

// Keys asked for once. Inputs are kept only when their key comes again, so
// the frames of words moving, each seen once, never push out the ones that
// hold still.
static NSCache<NSData *, NSNull *> *TextInputsSeen(void) {
  static NSCache *seen;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    seen = [[NSCache alloc] init];
    seen.countLimit = 4096;
  });
  return seen;
}

static NSCache<NSData *, TextInputs *> *TextInputsKept(void) {
  static NSCache *kept;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    kept = [[NSCache alloc] init];
    kept.totalCostLimit = TextInputsBudget;
  });
  return kept;
}

// How many of their own pixels to the em the distance fields keep at most.
// Distances change smoothly, so big type measures them at a fraction of the
// frame's resolution: at 4K a 700 pixel em measured in full cost 90 ms a frame
// whenever the words moved.
static const CGFloat TextFieldPixelsPerEm = 160;
// How far past the words' boxes glyphs may reach, in ems, as TextLayout allows
// for italics, accents and descenders, and in pixels for anti-aliasing.
static const CGFloat TextGlyphOverhang = 0.25, TextGlyphOverhangPixels = 2;
// How far past the words' boxes the pen strokes are measured, in ems. A layer
// writing with the pen writes what the layers below draw around the letters,
// such as a shadow, which past the strokes' reach would stay unwritten until
// the writing ends.
static const CGFloat TextStrokeOverhang = 0.6;

// A region of the inputs' space in the host's pixels (the scene's
// inputsToFrame shows that space in the frame): where the glyphs land grown by
// `grow` frame pixels, within reach of the tile. Drawing and uploading whole
// frames cost 17 ms a frame at 4K. Null without glyphs.
static CGRect TextInputRegion(TextScene *scene, CGSize frame, CGRect image, CGRect tile, CGFloat grow, CGFloat reach) {
  CGRect glyphs = scene.inputGlyphBounds;
  if (CGRectIsNull(glyphs)) return CGRectNull;
  CGFloat scaleX = CGRectGetWidth(image) / frame.width, scaleY = CGRectGetHeight(image) / frame.height;
  CGRect grown = CGRectInset(glyphs, -grow, -grow);
  CGRect region = CGRectIntegral(CGRectMake(CGRectGetMinX(image) + grown.origin.x * scaleX,
                                            CGRectGetMinY(image) + grown.origin.y * scaleY, grown.size.width * scaleX,
                                            grown.size.height * scaleY));
  CGRect tileFrame = CGRectMake((CGRectGetMinX(tile) - CGRectGetMinX(image)) / scaleX, (CGRectGetMinY(tile) - CGRectGetMinY(image)) / scaleY,
                                CGRectGetWidth(tile) / scaleX, CGRectGetHeight(tile) / scaleY);
  CGRect seen = CGRectApplyAffineTransform(tileFrame, CGAffineTransformInvert(scene.inputsToFrame));
  seen = CGRectInset(seen, -(reach + scene.em), -(reach + scene.em));
  return CGRectIntegral(CGRectIntersection(
      region, CGRectMake(CGRectGetMinX(image) + seen.origin.x * scaleX, CGRectGetMinY(image) + seen.origin.y * scaleY,
                         seen.size.width * scaleX, seen.size.height * scaleY)));
}

static CGRect TextFrameRectOf(CGRect host, CGRect image, CGFloat scaleX, CGFloat scaleY) {
  return CGRectMake((CGRectGetMinX(host) - CGRectGetMinX(image)) / scaleX, (CGRectGetMinY(host) - CGRectGetMinY(image)) / scaleY,
                    CGRectGetWidth(host) / scaleX, CGRectGetHeight(host) / scaleY);
}

BOOL TextInputsEncodeFieldCoverage(TextInputs *inputs, RSMetal *metal, id<MTLCommandBuffer> commands, BOOL scratch,
                                   id<MTLTexture> _Nullable *coverage, id<MTLTexture> _Nullable *values,
                                   id<MTLTexture> _Nullable *owners) {
  if (inputs.fieldFactor == 1 && simd_equal(inputs.fieldOrigin, (simd_int2){0, 0}) && inputs.fieldWidth == inputs.shape.width &&
      inputs.fieldHeight == inputs.shape.height) {
    if (coverage) *coverage = inputs.shape;
    if (values) *values = inputs.opacity;
    if (owners) *owners = inputs.owners;
    return YES;
  }
  id<MTLTexture> (^make)(MTLPixelFormat) = ^id<MTLTexture>(MTLPixelFormat format) {
    return scratch ? [metal scratchTextureWithFormat:format width:inputs.fieldWidth height:inputs.fieldHeight forCommands:commands]
                   : [metal textureWithFormat:format width:inputs.fieldWidth height:inputs.fieldHeight];
  };
  uint32_t factor = (uint32_t)inputs.fieldFactor;
  BOOL (^reduce)(id<MTLTexture>, RSDownsampleMode, MTLPixelFormat, id<MTLTexture> _Nullable *) =
      ^BOOL(id<MTLTexture> source, RSDownsampleMode mode, MTLPixelFormat format, id<MTLTexture> _Nullable *into) {
        if (!into) return YES;
        *into = make(format);
        return *into && RSEncodeDownsample(metal, commands, source, inputs.fieldOrigin, factor, mode, *into);
      };
  return reduce(inputs.shape, RSDownsampleAverage, MTLPixelFormatRGBA8Unorm, coverage) &&
         reduce(inputs.opacity, RSDownsampleMax, MTLPixelFormatRGBA8Unorm, values) &&
         reduce(inputs.owners, RSDownsampleCentre, MTLPixelFormatR8Unorm, owners);
}

TextInputs *TextInputsFor(TextScene *scene, CGSize frame, CGRect image, CGRect tile, RSMetal *metal,
                          id<MTLCommandBuffer> commands, BOOL measureText, BOOL measureSaid, BOOL measureStrokes,
                          BOOL *fresh) {
  *fresh = NO;
  CGFloat scaleX = CGRectGetWidth(image) / frame.width, scaleY = CGRectGetHeight(image) / frame.height;
  CGFloat reach = scene ? (TextInputReach + scene.state.look.outlineWidth) * scene.em : 0;
  // The glyphs, and the pen strokes, whose segment numbers must come through
  // exactly, are drawn at full resolution only around the letters, and the
  // glyphs' distances measured further out at fewer pixels to the em. Big
  // inputs measured in full outgrew what the kept inputs may hold, so every
  // frame drew them anew.
  CGRect fields = scene ? TextInputRegion(scene, frame, image, tile, reach, reach) : CGRectNull, region = fields;
  NSUInteger factor = 1;
  if (scene && !CGRectIsNull(fields)) {
    factor = MAX((NSUInteger)1, (NSUInteger)floor(scene.em * scaleX / TextFieldPixelsPerEm));
    CGFloat overhang = (measureStrokes ? TextStrokeOverhang : TextGlyphOverhang) * scene.em + TextGlyphOverhangPixels / scaleX;
    region = TextInputRegion(scene, frame, image, tile, overhang, reach);
  }
  NSUInteger fieldWidth = CGRectIsNull(fields) ? 1 : (NSUInteger)ceil(CGRectGetWidth(fields) / factor);
  NSUInteger fieldHeight = CGRectIsNull(fields) ? 1 : (NSUInteger)ceil(CGRectGetHeight(fields) / factor);
  if (!CGRectIsNull(fields)) fields.size = CGSizeMake(fieldWidth * factor, fieldHeight * factor);
  NSMutableData *key = scene ? [scene.inputKey mutableCopy] : [NSMutableData data];
  const double placed[] = {frame.width, frame.height, image.origin.x, image.origin.y, image.size.width, image.size.height,
                           region.origin.x, region.origin.y, region.size.width, region.size.height, fields.origin.x,
                           fields.origin.y, fields.size.width, fields.size.height, reach, factor,
                           measureText, measureSaid, measureStrokes};
  [key appendBytes:placed length:sizeof placed];
  TextInputs *kept = [TextInputsKept() objectForKey:key];
  if (kept) return kept;

  NSUInteger width = CGRectIsNull(region) ? 1 : (NSUInteger)CGRectGetWidth(region);
  NSUInteger height = CGRectIsNull(region) ? 1 : (NSUInteger)CGRectGetHeight(region);
  NSMutableData *shape = [NSMutableData dataWithLength:width * height * 4];
  NSMutableData *opacity = [NSMutableData dataWithLength:width * height * 4];
  NSMutableData *words = [NSMutableData dataWithLength:width * height];
  BOOL ownCharacters = scene.characters && scene.characters.count <= TextOwnedCharacterLimit;
  NSMutableData *characters = ownCharacters ? [NSMutableData dataWithLength:width * height] : nil;
  if (!CGRectIsNull(region) && !TextRasterizeInputs(scene, frame, image, region, shape.mutableBytes, opacity.mutableBytes,
                                                    words.mutableBytes, characters.mutableBytes))
    return nil;
  TextInputs *inputs = [[TextInputs alloc] init];
  // With no glyphs the inputs sit far off the frame, so every lookup misses
  // them.
  CGRect nowhere = CGRectMake(-1e6, -1e6, 1, 1);
  inputs.frame = CGRectIsNull(region) ? nowhere : TextFrameRectOf(region, image, scaleX, scaleY);
  inputs.fieldFrame = CGRectIsNull(fields) ? nowhere : TextFrameRectOf(fields, image, scaleX, scaleY);
  inputs.fieldFactor = factor;
  inputs.fieldWidth = fieldWidth;
  inputs.fieldHeight = fieldHeight;
  inputs.fieldOrigin = CGRectIsNull(fields) ? (simd_int2){0, 0}
                                            : (simd_int2){(int)(CGRectGetMinX(fields) - CGRectGetMinX(region)),
                                                          (int)(CGRectGetMinY(fields) - CGRectGetMinY(region))};
  id<MTLDevice> device = metal.device;
  inputs.shape = TextUploadedTexture(device, shape.bytes, width, height, MTLPixelFormatRGBA8Unorm, 4);
  inputs.opacity = TextUploadedTexture(device, opacity.bytes, width, height, MTLPixelFormatRGBA8Unorm, 4);
  inputs.words = TextUploadedTexture(device, words.bytes, width, height, MTLPixelFormatR8Unorm, 1);
  inputs.ownersAreCharacters = ownCharacters;
  inputs.owners = ownCharacters ? TextUploadedTexture(device, characters.bytes, width, height, MTLPixelFormatR8Unorm, 1) : inputs.words;
  BOOL said = measureSaid && scene && scene.said.word != NSNotFound;
  id<MTLTexture> unmeasured = (!measureText || !said || !measureStrokes)
                                  ? [metal textureWithFormat:MTLPixelFormatRGBA16Float width:1 height:1]
                                  : nil;
  inputs.textField = measureText ? [metal textureWithFormat:MTLPixelFormatRGBA16Float width:fieldWidth height:fieldHeight] : unmeasured;
  inputs.insideField = measureText ? [metal textureWithFormat:MTLPixelFormatR16Float width:fieldWidth height:fieldHeight] : unmeasured;
  inputs.saidField = said ? [metal textureWithFormat:MTLPixelFormatRGBA16Float width:fieldWidth height:fieldHeight] : unmeasured;
  float reachPixels = (float)(reach * scaleX / factor);
  // Nothing inside a letter lies deeper than half its stroke, so the distance
  // inside is measured only half an em in.
  float insideReach = scene ? (float)(TextInsideReach * scene.em * scaleX / factor) : 1;
  if (!inputs.shape || !inputs.opacity || !inputs.words || !inputs.owners || !inputs.textField || !inputs.insideField || !inputs.saidField)
    return nil;
  id<MTLTexture> coverage = nil, values = nil;
  if ((measureText || said) && !TextInputsEncodeFieldCoverage(inputs, metal, commands, YES, &coverage, &values, NULL))
    return nil;
  if ((measureText &&
       (!RSEncodeDistanceField(metal, commands, coverage, values, (simd_uint2){0, 1}, reachPixels, inputs.textField) ||
        !RSEncodeInsideDistanceField(metal, commands, coverage, 0, insideReach, inputs.insideField))) ||
      (said && !RSEncodeDistanceField(metal, commands, coverage, values, (simd_uint2){2, 3}, reachPixels, inputs.saidField)))
    return nil;
  inputs.strokeField = inputs.strokeSegments = inputs.strokeOwner = unmeasured;
  if (measureStrokes && !CGRectIsNull(region)) {
    id<MTLTexture> strokeField = nil, strokeSegments = nil, strokeOwner = nil;
    if (!TextMeasureStrokes(scene, frame, image, region, shape.bytes, metal, commands, (float)(reach * scaleX), &strokeField,
                            &strokeSegments, &strokeOwner))
      return nil;
    inputs.strokeField = strokeField;
    inputs.strokeSegments = strokeSegments;
    inputs.strokeOwner = strokeOwner;
  }
  if ([TextInputsSeen() objectForKey:key]) {
    inputs.key = key;
    inputs.cost = width * height * (4 + 4 + 1 + (measureStrokes ? 24 : 0)) +
                  fieldWidth * fieldHeight * ((measureText ? 10 : 0) + (said ? 8 : 0));
  } else {
    [TextInputsSeen() setObject:NSNull.null forKey:key];
  }
  *fresh = YES;
  return inputs;
}

void TextInputsKeep(TextInputs *inputs) {
  if (inputs.key) [TextInputsKept() setObject:inputs forKey:inputs.key cost:inputs.cost];
}

void TextInputsKeepOwners(TextInputs *inputs, id<MTLTexture> owners) {
  if (!inputs.key || inputs.ownerField) return;
  inputs.ownerField = owners;
  inputs.cost += owners.width * owners.height * 8;
  TextInputsKeep(inputs);
}

void TextInputsRelease(void) {
  [TextInputsKept() removeAllObjects];
  [TextInputsSeen() removeAllObjects];
}

static struct {
  os_unfair_lock lock;
  CFAbsoluteTime last;
  BOOL holding;
  dispatch_source_t timer;
} TextInputsIdle = {OS_UNFAIR_LOCK_INIT, 0, NO, NULL};

static NSHashTable<RSMetal *> *TextInputsDevices(void) {
  static NSHashTable *devices;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ devices = [NSHashTable weakObjectsHashTable]; });
  return devices;
}

static void TextInputsCheckIdle(void) {
  os_unfair_lock_lock(&TextInputsIdle.lock);
  BOOL idle = TextInputsIdle.holding && CFAbsoluteTimeGetCurrent() - TextInputsIdle.last >= TextInputsIdleSeconds;
  NSArray<RSMetal *> *devices = nil;
  if (idle) {
    TextInputsIdle.holding = NO;
    devices = TextInputsDevices().allObjects;
    [TextInputsDevices() removeAllObjects];
  }
  os_unfair_lock_unlock(&TextInputsIdle.lock);
  if (!idle) return;
  TextInputsRelease();
  for (RSMetal *metal in devices) [metal releaseScratchTextures];
}

void TextInputsNoteRender(RSMetal *metal) {
  os_unfair_lock_lock(&TextInputsIdle.lock);
  TextInputsIdle.last = CFAbsoluteTimeGetCurrent();
  TextInputsIdle.holding = YES;
  [TextInputsDevices() addObject:metal];
  if (!TextInputsIdle.timer) {
    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    uint64_t interval = (uint64_t)(TextInputsIdleCheck * NSEC_PER_SEC);
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)interval), interval, interval / 4);
    dispatch_source_set_event_handler(timer, ^{ TextInputsCheckIdle(); });
    dispatch_resume(timer);
    TextInputsIdle.timer = timer;
  }
  os_unfair_lock_unlock(&TextInputsIdle.lock);
}
