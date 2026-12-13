/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMotionBlur.h"

#import "TextChain.h"
#import "TextInputs.h"

const NSUInteger TextExposureSamplesFewest = 8, TextExposureSamplesMost = 48;

// Below these a frame is drawn sharp: under a pixel and a half of travel and
// a hundredth of opacity no smear shows.
static const CGFloat TextExposureStill = 1.5, TextExposureFadeStill = 0.01;
// Consecutive samples land this many pixels apart at most.
static const CGFloat TextExposureSpacing = 0.75;
// How many samples may wait on the GPU at once.
static const long TextExposureSamplesAhead = 3;
// A layer that moves by itself is blurred when its picture at the shutter's
// opening and closing differ by a few pixels; how far its drawing travelled
// is the layer's own affair, so it takes a set number of samples.
static const NSUInteger TextExposureChangedPixels = 8, TextExposureLayerSamples = 16;
static const float TextExposureChange = 2.0f / 255;

// Where the said word's mark sits, in the space its transform moves.
static CGRect TextSaidBox(TextSaidGeometry geometry) {
  CGFloat t = geometry.slide;
  return CGRectMake(CGRectGetMinX(geometry.from) + (CGRectGetMinX(geometry.to) - CGRectGetMinX(geometry.from)) * t,
                    CGRectGetMinY(geometry.from) + (CGRectGetMinY(geometry.to) - CGRectGetMinY(geometry.from)) * t,
                    CGRectGetWidth(geometry.from) + (CGRectGetWidth(geometry.to) - CGRectGetWidth(geometry.from)) * t,
                    CGRectGetHeight(geometry.from) + (CGRectGetHeight(geometry.to) - CGRectGetHeight(geometry.from)) * t);
}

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
  // A mark on the said word slides between words and fades by itself.
  TextSaidGeometry from = opened.saidGeometry, to = closed.saidGeometry;
  if (from.said && to.said) {
    CGRect boxes[2] = {TextSaidBox(from), TextSaidBox(to)};
    CGAffineTransform moves[2] = {from.transform, to.transform};
    for (int c = 0; c < 4; ++c) {
      CGPoint corner[2];
      for (int end = 0; end < 2; ++end) {
        CGRect box = boxes[end];
        CGPoint at = {c & 1 ? CGRectGetMaxX(box) : CGRectGetMinX(box), c & 2 ? CGRectGetMaxY(box) : CGRectGetMinY(box)};
        corner[end] = CGPointApplyAffineTransform(at, moves[end]);
      }
      travel = MAX(travel, hypot(corner[1].x - corner[0].x, corner[1].y - corner[0].y) * pixels);
    }
    fade = MAX(fade, fabs(to.fade - from.fade));
  } else if (from.said != to.said) {
    fade = 1;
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
  BOOL exposed = closed && timing.exposure > 0 && timing.duration > 0 && opens < timing.elapsed;
  TextScene *opened = exposed ? [TextScene sceneWithState:[state stateAtElapsed:opens] frame:frame] : nil;
  NSUInteger samples = opened ? TextExposureSamples(opened, closed, CGRectGetWidth(image) / frame.width) : 0;
  BOOL layersMove = opened && !samples && state.look.movesByItself;
  if ((!samples && !layersMove) || metal.device.readWriteTextureSupport < MTLReadWriteTextureTier2)
    return TextRenderScene(closed, frame, image, tile, metal, output, error);
  // One queue runs everything in the order it is committed, so nothing waits
  // for what came before: the next sample's glyphs are drawn while the GPU
  // works through the earlier ones. What `finish` copies out is held for it,
  // committed last.
  id<MTLCommandQueue> queue = [metal nextQueue];
  id<MTLCommandBuffer> finish = [queue commandBuffer];
  id<MTLTexture> sum = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float
                                                 width:output.width
                                                height:output.height
                                           forCommands:finish];
  if (!finish || !sum) return TextRenderScene(closed, frame, image, tile, metal, output, error);
  if (layersMove) {
    // Whether a layer moved shows only in what it draws: the frame is drawn
    // as the shutter opens and as it closes, and blurred if they differ.
    id<MTLCommandBuffer> compare = [queue commandBuffer];
    id<MTLTexture> before = compare ? [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float
                                                                width:output.width
                                                               height:output.height
                                                          forCommands:compare]
                                    : nil;
    id<MTLBuffer> changed = [metal.device newBufferWithLength:sizeof(uint32_t) options:MTLResourceStorageModeShared];
    TextInputs *drawn = nil, *drawnBefore = nil;
    if (!before || !changed) return TextRenderScene(closed, frame, image, tile, metal, output, error);
    *(uint32_t *)changed.contents = 0;
    compare.label = @"Text Exposure Compare";
    if (!TextEncodeScene(closed, frame, image, tile, metal, compare, sum, &drawn, error) ||
        !TextEncodeScene(opened, frame, image, tile, metal, compare, before, &drawnBefore, error) ||
        !RSEncodeCountDifferences(metal, compare, sum, before, TextExposureChange, changed)) {
      [compare commit];
      return NO;
    }
    [compare commit];
    [compare waitUntilCompleted];
    if (compare.status != MTLCommandBufferStatusCompleted) {
      if (error) *error = TextExposureError(@"The GPU could not draw the text.");
      return NO;
    }
    if (drawn) TextInputsKeep(drawn);
    if (*(uint32_t *)changed.contents <= TextExposureChangedPixels) {
      // Nothing moved: the frame as the shutter closes is the frame.
      finish.label = @"Text Exposure";
      if (!RSEncodeCopy(metal, finish, sum, output, (simd_uint2){0, 0})) return NO;
      [finish commit];
      [finish waitUntilCompleted];
      return finish.status == MTLCommandBufferStatusCompleted;
    }
    samples = TextExposureLayerSamples;
  }
  // Each sample holds a frame-sized texture until the GPU is done with it, so
  // only a few run ahead of the GPU at once.
  dispatch_semaphore_t ahead = dispatch_semaphore_create(TextExposureSamplesAhead);
  // When only a layer or the said word's mark moves, every sample draws the
  // same glyph inputs; once the commands of one that drew them complete,
  // they are kept and the rest reuse them.
  TextInputs *unkept = nil;
  NSData *unkeptKey = nil;
  id<MTLCommandBuffer> unkeptCommands = nil;
  for (NSUInteger index = 0; index < samples; ++index) {
    // Samples sit in the middle of equal slices of the exposure, the last
    // just short of the frame's own moment.
    double at = opens + (timing.elapsed - opens) * (index + 0.5) / samples;
    TextScene *scene = [TextScene sceneWithState:[state stateAtElapsed:at] frame:frame];
    if (unkept && [scene.inputKey isEqualToData:unkeptKey]) {
      [unkeptCommands waitUntilCompleted];
      TextInputsKeep(unkept);
      unkept = nil;
    }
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
    TextInputs *drawn = nil;
    if (!sample || !TextEncodeScene(scene, frame, image, tile, metal, commands, sample, &drawn, error) ||
        !RSEncodeAccumulate(metal, commands, sample, sum, 1.0f / samples, index == 0)) {
      if (error && !*error) *error = TextExposureError(@"The GPU could not blur the text's motion.");
      [commands commit];
      return NO;
    }
    [commands commit];
    if (drawn) {
      unkept = drawn;
      unkeptKey = scene.inputKey;
      unkeptCommands = commands;
    }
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
