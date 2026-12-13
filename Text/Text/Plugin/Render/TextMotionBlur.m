/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMotionBlur.h"

#import "TextChain.h"

const NSUInteger TextExposureSamplesFewest = 8, TextExposureSamplesMost = 48;

// Below these a frame is drawn sharp: under a pixel and a half of travel and
// a hundredth of opacity no smear shows.
static const CGFloat TextExposureStill = 1.5, TextExposureFadeStill = 0.01;
// Consecutive samples land this many pixels apart at most.
static const CGFloat TextExposureSpacing = 0.75;
// How many samples may wait on the GPU at once.
static const long TextExposureSamplesAhead = 3;

NSUInteger TextExposureSamples(TextScene *opened, TextScene *closed, CGFloat pixels) {
  NSArray<TextWord *> *words = closed.layout.words;
  if (opened.layout.words.count != words.count) return 0;
  CGFloat travel = 0, fade = 0;
  for (NSUInteger i = 0; i < words.count; ++i) {
    fade = MAX(fade, fabs([closed opacityOfWord:i] - [opened opacityOfWord:i]));
    CGAffineTransform from = CGAffineTransformConcat([opened transformOfWord:i], opened.wholeTransform);
    CGAffineTransform to = CGAffineTransformConcat([closed transformOfWord:i], closed.wholeTransform);
    // A word's corners are as far from its middle as anything it draws, so
    // the furthest a corner went is how far the word smears.
    CGRect box = words[i].bounds;
    CGPoint corners[4] = {{CGRectGetMinX(box), CGRectGetMinY(box)},
                          {CGRectGetMaxX(box), CGRectGetMinY(box)},
                          {CGRectGetMinX(box), CGRectGetMaxY(box)},
                          {CGRectGetMaxX(box), CGRectGetMaxY(box)}};
    for (int c = 0; c < 4; ++c) {
      CGPoint a = CGPointApplyAffineTransform(corners[c], from), b = CGPointApplyAffineTransform(corners[c], to);
      travel = MAX(travel, hypot(b.x - a.x, b.y - a.y) * pixels);
    }
  }
  if (travel < TextExposureStill && fade < TextExposureFadeStill) return 0;
  CGFloat count = ceil(travel / TextExposureSpacing) + 1;
  return (NSUInteger)MIN(MAX(count, TextExposureSamplesFewest), TextExposureSamplesMost);
}

static NSError *TextExposureError(NSString *description) {
  return [NSError errorWithDomain:@"com.keyframeless.Text" code:2 userInfo:@{NSLocalizedDescriptionKey : description}];
}

BOOL TextRenderExposed(TextState *state, CGSize frame, CGRect image, CGRect tile, RSMetal *metal, id<MTLTexture> output,
                       NSError **error) {
  TextTiming timing = state.timing;
  TextScene *closed = [TextScene sceneWithState:state frame:frame];
  double opens = MAX(timing.elapsed - timing.exposure, 0);
  NSUInteger samples = 0;
  if (closed && timing.exposure > 0 && timing.duration > 0 && opens < timing.elapsed) {
    TextScene *opened = [TextScene sceneWithState:[state stateAtElapsed:opens] frame:frame];
    if (opened) samples = TextExposureSamples(opened, closed, CGRectGetWidth(image) / frame.width);
  }
  if (!samples) return TextRenderScene(closed, frame, image, tile, metal, output, error);
  if (metal.device.readWriteTextureSupport < MTLReadWriteTextureTier2)
    return TextRenderScene(closed, frame, image, tile, metal, output, error);
  // One queue runs the samples in the order they are committed, so none waits
  // for the one before: the next sample's glyphs are drawn while the GPU
  // works through the earlier ones. Each sample has its own scratch texture,
  // free again once its commands complete, and the sum is held for `finish`,
  // committed last.
  id<MTLCommandQueue> queue = [metal nextQueue];
  id<MTLCommandBuffer> finish = [queue commandBuffer];
  id<MTLTexture> sum = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float
                                                 width:output.width
                                                height:output.height
                                           forCommands:finish];
  if (!finish || !sum) return TextRenderScene(closed, frame, image, tile, metal, output, error);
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
    id<MTLTexture> sample = commands ? [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float
                                                                 width:output.width
                                                                height:output.height
                                                           forCommands:commands]
                                     : nil;
    // A sample's inputs are drawn for one moment of moving text, so they are
    // not kept for later frames.
    TextInputs *drawn = nil;
    if (!sample || !TextEncodeScene(scene, frame, image, tile, metal, commands, sample, &drawn, error) ||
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
