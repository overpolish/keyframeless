/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMotionBlur.h"

#import "TextChain.h"
#import "TextInputs.h"

const NSUInteger TextExposureSamplesFewest = 8, TextExposureSamplesMost = 48;

// Under a pixel and a half of travel no smear shows, so the frame is drawn
// sharp.
static const CGFloat TextExposureStill = 1.5;
// Consecutive samples land this many pixels apart at most.
static const CGFloat TextExposureSpacing = 0.75;
// How many samples may wait on the GPU at once.
static const long TextExposureSamplesAhead = 3;

// How far a box's corners moved from `from` to `to`, at most.
static CGFloat TextBoxTravel(CGRect box, CGAffineTransform from, CGAffineTransform to) {
  CGPoint corners[4] = {{CGRectGetMinX(box), CGRectGetMinY(box)},
                        {CGRectGetMaxX(box), CGRectGetMinY(box)},
                        {CGRectGetMinX(box), CGRectGetMaxY(box)},
                        {CGRectGetMaxX(box), CGRectGetMaxY(box)}};
  CGFloat travel = 0;
  for (int c = 0; c < 4; ++c) {
    CGPoint a = CGPointApplyAffineTransform(corners[c], from), b = CGPointApplyAffineTransform(corners[c], to);
    travel = MAX(travel, hypot(b.x - a.x, b.y - a.y));
  }
  return travel;
}

// How far any word's corner moved between the two scenes, in frame pixels: a
// word's corners are as far from its middle as anything it draws, so that is
// how far the furthest part of the text smears.
static CGFloat TextWordTravel(TextScene *opened, TextScene *closed) {
  NSArray<TextWord *> *words = closed.layout.words;
  if (opened.layout.words.count != words.count) return 0;
  CGFloat travel = 0;
  for (NSUInteger i = 0; i < words.count; ++i)
    travel = MAX(travel, TextBoxTravel(words[i].bounds, CGAffineTransformConcat([opened transformOfWord:i], opened.wholeTransform),
                                       CGAffineTransformConcat([closed transformOfWord:i], closed.wholeTransform)));
  return travel;
}

// The same for each character, while characters move.
static CGFloat TextCharacterTravel(TextScene *opened, TextScene *closed) {
  NSArray<TextCharacter *> *characters = closed.characters;
  if (opened.characters.count != characters.count) return 0;
  CGFloat travel = 0;
  for (NSUInteger i = 0; i < characters.count; ++i) {
    NSUInteger word = characters[i].word;
    travel = MAX(travel, TextBoxTravel(characters[i].bounds,
                                       CGAffineTransformConcat([opened transformOfCharacter:i word:word], opened.wholeTransform),
                                       CGAffineTransformConcat([closed transformOfCharacter:i word:word], closed.wholeTransform)));
  }
  return travel;
}

NSUInteger TextExposureSamples(TextScene *opened, TextScene *closed, CGFloat pixels) {
  CGFloat travel = MAX(TextWordTravel(opened, closed), TextCharacterTravel(opened, closed)) * pixels;
  if (travel < TextExposureStill) return 0;
  CGFloat count = ceil(travel / TextExposureSpacing) + 1;
  return (NSUInteger)MIN(MAX(count, TextExposureSamplesFewest), TextExposureSamplesMost);
}

static NSError *TextExposureError(NSString *description) {
  return [NSError errorWithDomain:@"com.keyframeless.Text" code:2 userInfo:@{NSLocalizedDescriptionKey : description}];
}

// Every sample a whole render of the layers at its moment, averaged.
static BOOL TextRenderBlended(TextState *state, TextScene *closed, double opens, NSUInteger samples, CGSize frame,
                              CGRect image, CGRect tile, RSMetal *metal, id<MTLTexture> output, TextBackdrop *backdrop,
                              NSError **error) {
  TextTiming timing = state.timing;
  // One queue runs the samples in the order they are committed, so none waits
  // for the one before: the next sample's glyphs are drawn while the GPU
  // works through the earlier ones. The sum is held for `finish`, committed
  // last.
  id<MTLCommandQueue> queue = [metal nextQueue];
  id<MTLCommandBuffer> finish = [queue commandBuffer];
  id<MTLTexture> sum = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float
                                                 width:output.width
                                                height:output.height
                                           forCommands:finish];
  if (!finish || !sum) return TextRenderScene(closed, frame, image, tile, metal, output, backdrop, error);
  // Each sample holds a frame-sized texture until the GPU is done with it, so
  // only a few run ahead of the GPU at once.
  dispatch_semaphore_t ahead = dispatch_semaphore_create(TextExposureSamplesAhead);
  for (NSUInteger index = 0; index < samples; ++index) {
    // Samples sit in the middle of equal slices of the exposure, the last
    // just short of the frame's own moment.
    double at = opens + (timing.elapsed - opens) * (index + 0.5) / samples;
    TextScene *scene = [TextScene sceneWithState:[state stateAtElapsed:at] frame:frame];
    dispatch_semaphore_wait(ahead, DISPATCH_TIME_FOREVER);
    id<MTLCommandBuffer> commands = [queue commandBuffer];
    commands.label = @"Text Exposure Sample";
    [commands addCompletedHandler:^(id<MTLCommandBuffer> __unused done) {
      dispatch_semaphore_signal(ahead);
    }];
    id<MTLTexture> sample = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float
                                                      width:output.width
                                                     height:output.height
                                                forCommands:commands];
    // A sample's inputs are drawn for one moment of moving words, so they are
    // not kept for later frames.
    TextInputs *drawn = nil;
    BOOL fresh = NO;
    if (!sample || !TextEncodeScene(scene, frame, image, tile, metal, commands, sample, nil, backdrop, &drawn, &fresh, error) ||
        !RSEncodeAccumulate(metal, commands, sample, sum, 1.0f / samples, index == 0)) {
      if (error && !*error) *error = TextExposureError(@"The GPU could not blur the text's motion.");
      [commands commit];
      return NO;
    }
    [commands commit];
  }
  finish.label = @"Text Exposure";
  if (!RSEncodeCopy(metal, finish, sum, output, (simd_uint2){0, 0})) {
    if (error) *error = TextExposureError(@"The GPU could not draw into the output.");
    return NO;
  }
  [finish commit];
  [finish waitUntilCompleted];
  if (finish.status != MTLCommandBufferStatusCompleted) {
    if (error) *error = TextExposureError(@"The GPU could not draw the text.");
    return NO;
  }
  return YES;
}

// One render smeared along the way each word went: every pixel follows the
// word nearest it, or its character while characters move, so what a layer
// draws around a word moves with it, or the
// word a layer claimed it for away from the glyphs, as an extrusion running
// towards another word is, and pixels beyond reach of any word follow the
// whole text.
static BOOL TextRenderSmeared(TextScene *opened, TextScene *closed, CGSize frame, CGRect image, CGRect tile,
                              RSMetal *metal, id<MTLTexture> output, TextBackdrop *backdrop, NSError **error) {
  id<MTLCommandBuffer> commands = [[metal nextQueue] commandBuffer];
  id<MTLTexture> picture = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:output.width height:output.height forCommands:commands];
  id<MTLTexture> smeared = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:output.width height:output.height forCommands:commands];
  id<MTLTexture> claims = [metal scratchTextureWithFormat:MTLPixelFormatR8Unorm width:output.width height:output.height forCommands:commands];
  if (!commands || !picture || !smeared || !claims) return TextRenderScene(closed, frame, image, tile, metal, output, backdrop, error);
  commands.label = @"Text Smear";
  TextInputs *inputs = nil;
  BOOL fresh = NO;
  if (!TextEncodeScene(closed, frame, image, tile, metal, commands, picture, claims, backdrop, &inputs, &fresh, error)) {
    [commands commit];
    return NO;
  }
  // Which piece each pixel follows: the piece under the nearest glyph pixel,
  // its character while characters move, else its word, found across the
  // inputs, which reach as far as the layers draw around the glyphs; a pixel
  // past a nearer reach would stop smearing where a word's outline or glow
  // trails behind it.
  // They depend only on the inputs, so inputs that are kept keep them too.
  // Measured at the distance fields' resolution over their frame.
  NSUInteger fieldWidth = inputs.fieldWidth, fieldHeight = inputs.fieldHeight;
  float reach = (float)MIN(MAX(fieldWidth, fieldHeight), 1024);
  id<MTLTexture> owners = inputs.ownerField, coverage = nil, pieces = nil;
  BOOL measure = !owners;
  if (measure) {
    owners = inputs.keepable ? [metal textureWithFormat:MTLPixelFormatRGBA16Float width:fieldWidth height:fieldHeight]
                             : [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:fieldWidth height:fieldHeight forCommands:commands];
    if (!TextInputsEncodeFieldCoverage(inputs, metal, commands, YES, &coverage, NULL, &pieces)) owners = nil;
  }
  // Motion 0 is the whole text's; motion k is piece k - 1's, as the owners
  // number them, and with characters the words' follow theirs, for what the
  // layers claim for a word. Each maps where a point is now to where it was
  // as the shutter opened.
  NSArray<TextCharacter *> *characters = inputs.ownersAreCharacters ? closed.characters : nil;
  NSUInteger shift = characters.count, words = closed.layout.words.count, count = shift + words;
  NSMutableData *motions = [NSMutableData dataWithLength:(count + 1) * 2 * sizeof(simd_float4)];
  simd_float4 *motion = motions.mutableBytes;
  for (NSUInteger k = 0; k <= count; ++k) {
    CGAffineTransform now = closed.wholeTransform, then = opened.wholeTransform;
    if (k && k <= shift) {
      NSUInteger word = characters[k - 1].word;
      now = CGAffineTransformConcat([closed transformOfCharacter:k - 1 word:word], now);
      then = CGAffineTransformConcat([opened transformOfCharacter:k - 1 word:word], then);
    } else if (k) {
      now = CGAffineTransformConcat([closed transformOfWord:k - 1 - shift], now);
      then = CGAffineTransformConcat([opened transformOfWord:k - 1 - shift], then);
    }
    CGAffineTransform back = CGAffineTransformConcat(CGAffineTransformInvert(now), then);
    motion[2 * k] = (simd_float4){(float)back.a, (float)back.b, (float)back.c, (float)back.d};
    motion[2 * k + 1] = (simd_float4){(float)back.tx, (float)back.ty, 0, 0};
  }
  CGFloat scaleX = CGRectGetWidth(image) / frame.width, scaleY = CGRectGetHeight(image) / frame.height;
  // The inputs may lie at rest, shown in the frame through the whole pose.
  CGAffineTransform rest = CGAffineTransformInvert(closed.inputsToFrame);
  RSSmearPlacement placement = {{(float)(1 / scaleX), (float)(1 / scaleY)},
                                {(float)((CGRectGetMinX(tile) - CGRectGetMinX(image)) / scaleX),
                                 (float)((CGRectGetMinY(tile) - CGRectGetMinY(image)) / scaleY)},
                                {(float)CGRectGetMinX(inputs.fieldFrame), (float)CGRectGetMinY(inputs.fieldFrame),
                                 (float)CGRectGetWidth(inputs.fieldFrame), (float)CGRectGetHeight(inputs.fieldFrame)},
                                {(float)rest.a, (float)rest.b, (float)rest.c, (float)rest.d},
                                {(float)rest.tx, (float)rest.ty, 0, 0}};
  if (!owners || (measure && !RSEncodeDistanceField(metal, commands, coverage, pieces, (simd_uint2){0, 0}, reach, owners)) ||
      !RSEncodeSmear(metal, commands, picture, owners, claims, (uint32_t)shift, placement, motions, smeared) ||
      !RSEncodeCopy(metal, commands, smeared, output, (simd_uint2){0, 0})) {
    if (error) *error = TextExposureError(@"The GPU could not blur the text's motion.");
    [commands commit];
    return NO;
  }
  [commands commit];
  [commands waitUntilCompleted];
  if (commands.status != MTLCommandBufferStatusCompleted) {
    if (error) *error = TextExposureError(@"The GPU could not draw the text.");
    return NO;
  }
  if (fresh) TextInputsKeep(inputs);
  if (measure && inputs.keepable) TextInputsKeepOwners(inputs, owners);
  return YES;
}

BOOL TextRenderExposed(TextState *state, CGSize frame, CGRect image, CGRect tile, RSMetal *metal, id<MTLTexture> output,
                       TextBackdrop *backdrop, NSError **error) {
  TextTiming timing = state.timing;
  TextMotionBlur blur = state.look.motionBlur;
  // Off leaves even the layers that blur themselves sharp.
  if (blur == TextMotionBlurOff && timing.exposure > 0) state = [state stateAtElapsed:timing.elapsed];
  TextScene *closed = [TextScene sceneWithState:state frame:frame];
  double opens = MAX(timing.elapsed - timing.exposure, 0);
  BOOL exposed = blur != TextMotionBlurOff && closed && timing.exposure > 0 && timing.duration > 0 && opens < timing.elapsed;
  TextScene *opened = exposed ? [TextScene sceneWithState:[state stateAtElapsed:opens] frame:frame] : nil;
  NSUInteger samples = opened ? TextExposureSamples(opened, closed, CGRectGetWidth(image) / frame.width) : 0;
  if (!samples) return TextRenderScene(closed, frame, image, tile, metal, output, backdrop, error);
  // The smear tells characters apart by byte-sized numbers, so a text with
  // more characters than that blends while its characters move.
  BOOL tooMany = closed.characters.count > TextOwnedCharacterLimit &&
                 TextCharacterTravel(opened, closed) * CGRectGetWidth(image) / frame.width >= TextExposureStill;
  if (blur == TextMotionBlurSmear && !tooMany)
    return TextRenderSmeared(opened, closed, frame, image, tile, metal, output, backdrop, error);
  if (metal.device.readWriteTextureSupport < MTLReadWriteTextureTier2)
    return TextRenderScene(closed, frame, image, tile, metal, output, backdrop, error);
  return TextRenderBlended(state, closed, opens, samples, frame, image, tile, metal, output, backdrop, error);
}
