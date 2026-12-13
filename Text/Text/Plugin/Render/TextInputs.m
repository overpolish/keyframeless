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
@property(nonatomic) id<MTLTexture> shape, opacity, words, textField, insideField, saidField, strokeField, strokeSegments,
    strokeOwner;
@property(nonatomic) CGRect frame;
@property(nonatomic, copy) NSData *key;
@property(nonatomic) NSUInteger cost;
@end

@implementation TextInputs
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

static id<MTLTexture> TextUploaded(id<MTLDevice> device, const uint8_t *bytes, NSUInteger width, NSUInteger height,
                                   MTLPixelFormat format, NSUInteger bytesPerPixel) {
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format
                                                                                       width:width
                                                                                      height:height
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageShaderRead;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> texture = [device newTextureWithDescriptor:descriptor];
  [texture replaceRegion:MTLRegionMake2D(0, 0, width, height) mipmapLevel:0 withBytes:bytes bytesPerRow:width * bytesPerPixel];
  return texture;
}

// The segments as rows of TextStrokeSegmentRow segments, two texels each; the
// rest of the last row lies far off, so no pixel finds it near.
static const NSUInteger TextStrokeSegmentRow = 1024;

static id<MTLTexture> TextSegmentTable(id<MTLDevice> device, NSData *segments) {
  NSUInteger count = segments.length / sizeof(TextStrokeSegment), rows = MAX((count + TextStrokeSegmentRow - 1) / TextStrokeSegmentRow, (NSUInteger)1);
  NSMutableData *table = [NSMutableData dataWithLength:rows * TextStrokeSegmentRow * sizeof(TextStrokeSegment)];
  TextStrokeSegment *row = table.mutableBytes;
  for (NSUInteger i = count; i < rows * TextStrokeSegmentRow; ++i) row[i] = (TextStrokeSegment){{1e9f, 1e9f}, {1e9f, 1e9f}, 2, 0, {0, 0}};
  memcpy(row, segments.bytes, segments.length);
  return TextUploaded(device, table.bytes, TextStrokeSegmentRow * 2, rows, MTLPixelFormatRGBA32Float, 16);
}

// Where the inputs cover, in the host's pixels: where the glyphs land and as
// far around them as shapes are measured, within reach of the tile. Drawing
// and uploading whole frames cost 17 ms a frame at 4K. Null without glyphs.
static CGRect TextInputRegion(TextScene *scene, CGSize frame, CGRect image, CGRect tile, CGFloat reach) {
  CGRect glyphs = scene.glyphBounds;
  if (CGRectIsNull(glyphs)) return CGRectNull;
  CGFloat scaleX = CGRectGetWidth(image) / frame.width, scaleY = CGRectGetHeight(image) / frame.height;
  CGRect grown = CGRectInset(glyphs, -reach, -reach);
  CGRect region = CGRectIntegral(CGRectMake(CGRectGetMinX(image) + grown.origin.x * scaleX,
                                            CGRectGetMinY(image) + grown.origin.y * scaleY, grown.size.width * scaleX,
                                            grown.size.height * scaleY));
  return CGRectIntersection(region, CGRectInset(tile, -(reach + scene.em) * scaleX, -(reach + scene.em) * scaleY));
}

TextInputs *TextInputsFor(TextScene *scene, CGSize frame, CGRect image, CGRect tile, RSMetal *metal,
                          id<MTLCommandBuffer> commands, BOOL measureText, BOOL measureSaid, BOOL measureStrokes,
                          BOOL *fresh) {
  *fresh = NO;
  CGFloat scaleX = CGRectGetWidth(image) / frame.width, scaleY = CGRectGetHeight(image) / frame.height;
  CGFloat reach = scene ? (TextInputReach + scene.state.look.outlineWidth) * scene.em : 0;
  CGRect region = scene ? TextInputRegion(scene, frame, image, tile, reach) : CGRectNull;
  NSMutableData *key = scene ? [scene.inputKey mutableCopy] : [NSMutableData data];
  const double placed[] = {frame.width, frame.height, image.origin.x, image.origin.y, image.size.width, image.size.height,
                           region.origin.x, region.origin.y, region.size.width, region.size.height, reach,
                           measureText, measureSaid, measureStrokes};
  [key appendBytes:placed length:sizeof placed];
  TextInputs *kept = [TextInputsKept() objectForKey:key];
  if (kept) return kept;

  NSUInteger width = CGRectIsNull(region) ? 1 : (NSUInteger)CGRectGetWidth(region);
  NSUInteger height = CGRectIsNull(region) ? 1 : (NSUInteger)CGRectGetHeight(region);
  NSMutableData *shape = [NSMutableData dataWithLength:width * height * 4];
  NSMutableData *opacity = [NSMutableData dataWithLength:width * height * 4];
  NSMutableData *words = [NSMutableData dataWithLength:width * height];
  if (!CGRectIsNull(region) &&
      !TextRasterizeInputs(scene, frame, image, region, shape.mutableBytes, opacity.mutableBytes, words.mutableBytes))
    return nil;
  TextInputs *inputs = [[TextInputs alloc] init];
  // With no glyphs the inputs sit far off the frame, so every lookup misses
  // them.
  inputs.frame = CGRectIsNull(region) ? CGRectMake(-1e6, -1e6, 1, 1)
                                      : CGRectMake((CGRectGetMinX(region) - CGRectGetMinX(image)) / scaleX,
                                                   (CGRectGetMinY(region) - CGRectGetMinY(image)) / scaleY,
                                                   CGRectGetWidth(region) / scaleX, CGRectGetHeight(region) / scaleY);
  id<MTLDevice> device = metal.device;
  inputs.shape = TextUploaded(device, shape.bytes, width, height, MTLPixelFormatRGBA8Unorm, 4);
  inputs.opacity = TextUploaded(device, opacity.bytes, width, height, MTLPixelFormatRGBA8Unorm, 4);
  inputs.words = TextUploaded(device, words.bytes, width, height, MTLPixelFormatR8Unorm, 1);
  BOOL said = measureSaid && scene && scene.said.word != NSNotFound;
  id<MTLTexture> unmeasured = (!measureText || !said || !measureStrokes)
                                  ? [metal textureWithFormat:MTLPixelFormatRGBA16Float width:1 height:1]
                                  : nil;
  inputs.textField = measureText ? [metal textureWithFormat:MTLPixelFormatRGBA16Float width:width height:height] : unmeasured;
  inputs.insideField = measureText ? [metal textureWithFormat:MTLPixelFormatR16Float width:width height:height] : unmeasured;
  inputs.saidField = said ? [metal textureWithFormat:MTLPixelFormatRGBA16Float width:width height:height] : unmeasured;
  float reachPixels = (float)(reach * scaleX);
  // Nothing inside a letter lies deeper than half its stroke, so the distance
  // inside is measured only half an em in.
  float insideReach = scene ? (float)(TextInsideReach * scene.em * scaleX) : 1;
  if (!inputs.shape || !inputs.opacity || !inputs.words || !inputs.textField || !inputs.insideField || !inputs.saidField ||
      (measureText &&
       (!RSEncodeDistanceField(metal, commands, inputs.shape, inputs.opacity, (simd_uint2){0, 1}, reachPixels, inputs.textField) ||
        !RSEncodeInsideDistanceField(metal, commands, inputs.shape, 0, insideReach, inputs.insideField))) ||
      (said && !RSEncodeDistanceField(metal, commands, inputs.shape, inputs.opacity, (simd_uint2){2, 3}, reachPixels,
                                      inputs.saidField)))
    return nil;
  inputs.strokeField = inputs.strokeSegments = inputs.strokeOwner = unmeasured;
  if (measureStrokes && !CGRectIsNull(region)) {
    // The strokes drawn thin and measured, so every pixel knows the stroke
    // segments nearest it, the earliest and latest where strokes cross: the
    // field's second channel measures the same strokes again to carry the
    // latest. It is kept in 32 bits a channel so the numbers come through
    // exactly.
    size_t pixels = width * height;
    NSMutableData *thin = [NSMutableData dataWithLength:pixels];
    NSMutableData *earliest = [NSMutableData dataWithLength:pixels * 2], *latest = [NSMutableData dataWithLength:pixels * 2];
    NSData *segments = nil;
    NSMutableData *owners = [NSMutableData dataWithLength:pixels * sizeof(simd_float2)];
    if (!TextRasterizeStrokes(scene, frame, image, region, shape.bytes, thin.mutableBytes, earliest.mutableBytes,
                              latest.mutableBytes, owners.mutableBytes, &segments))
      return nil;
    inputs.strokeOwner = TextUploaded(device, owners.bytes, width, height, MTLPixelFormatRG32Float, sizeof(simd_float2));
    NSMutableData *twice = [NSMutableData dataWithLength:pixels * 2], *both = [NSMutableData dataWithLength:pixels * 4];
    const uint8_t *cover = thin.bytes;
    const uint16_t *firstAt = earliest.bytes, *lastAt = latest.bytes;
    uint8_t *coverTwice = twice.mutableBytes;
    uint16_t *numbersAt = both.mutableBytes;
    for (size_t i = 0; i < pixels; ++i) {
      coverTwice[2 * i] = coverTwice[2 * i + 1] = cover[i];
      numbersAt[2 * i] = firstAt[i];
      numbersAt[2 * i + 1] = lastAt[i];
    }
    id<MTLTexture> coverage = TextUploaded(device, twice.bytes, width, height, MTLPixelFormatRG8Unorm, 2);
    id<MTLTexture> numbers = TextUploaded(device, both.bytes, width, height, MTLPixelFormatRG16Unorm, 4);
    inputs.strokeField = [metal textureWithFormat:MTLPixelFormatRGBA32Float width:width height:height];
    inputs.strokeSegments = TextSegmentTable(device, segments);
    if (!coverage || !numbers || !inputs.strokeField || !inputs.strokeSegments || !inputs.strokeOwner ||
        !RSEncodeDistanceField(metal, commands, coverage, numbers, (simd_uint2){0, 1}, reachPixels, inputs.strokeField))
      return nil;
  }
  if ([TextInputsSeen() objectForKey:key]) {
    inputs.key = key;
    inputs.cost = width * height * (4 + 4 + 1 + (measureText ? 10 : 0) + (said ? 8 : 0) + (measureStrokes ? 24 : 0));
  } else {
    [TextInputsSeen() setObject:NSNull.null forKey:key];
  }
  *fresh = YES;
  return inputs;
}

void TextInputsKeep(TextInputs *inputs) {
  if (inputs.key) [TextInputsKept() setObject:inputs forKey:inputs.key cost:inputs.cost];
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
