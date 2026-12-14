/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Motion blur: text and layers moving while the shutter is open blur along
// their paths, a smear reaches as far as blending renders does, and what a
// layer claims for a word moves with that word.
#import "SceneSupport.h"
#import "TextLookJSON.h"
#import "TextMotionBlur.h"

// `state` rendered with motion blur over a 1920 by 1080 frame, as RGBA floats.
static float *ExposedPixels(TextState *state) {
  RSMetal *metal = TestMetal();
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Float
                                                                                       width:1920
                                                                                      height:1080
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageRenderTarget;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> output = [metal.device newTextureWithDescriptor:descriptor];
  assert(TextRenderExposed(state, Frame.size, Frame, Frame, metal, output, nil, NULL));
  float *pixels = malloc(1920 * 1080 * 4 * sizeof(float));
  [output getBytes:pixels bytesPerRow:1920 * 4 * sizeof(float) fromRegion:MTLRegionMake2D(0, 0, 1920, 1080) mipmapLevel:0];
  return pixels;
}

// The coverage of `state` rendered with motion blur over a 1920 by 1080 frame.
static uint8_t *ExposedCoverage(TextState *state) {
  float *pixels = ExposedPixels(state);
  uint8_t *coverage = malloc(1920 * 1080);
  for (size_t i = 0; i < 1920 * 1080; ++i) coverage[i] = (uint8_t)lroundf(fminf(fmaxf(pixels[i * 4 + 3], 0), 1) * 255);
  free(pixels);
  return coverage;
}

static size_t Partial(const uint8_t *coverage) {
  size_t count = 0;
  for (size_t i = 0; i < 1920 * 1080; ++i) count += coverage[i] > 12 && coverage[i] < 230;
  return count;
}

// Text that moves while the shutter is open is blurred along its path: a
// word sliding across smears wider than it is drawn sharp, with more of its
// edge see-through, while a frame where it holds still, and a still, need no
// samples and draw sharp.
static void testMovingTextBlurs(void) {
  TextLook *slide = [TextLook lookWithJSONObject:@{
    @"motion" : @{@"in" : @{@"whole" : @[ @{@"property" : @"offsetX", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @-2}, @{@"atMs" : @400, @"value" : @0} ]} ]}}
  }];
  TextState *(^at)(double, double) = ^TextState *(double elapsed, double exposure) {
    return MakeState(@"Slide", MakeStyle(@"Helvetica Neue", 108), At(Centre), slide, (TextTiming){elapsed, 3, {YES, YES}, exposure});
  };
  const double frame = 1.0 / 30;
  TextScene *(^scene)(TextState *) = ^TextScene *(TextState *state) {
    return [TextScene sceneWithState:state frame:Frame.size];
  };
  // Two ems at 108 pixels in 0.4 seconds is 18 pixels a frame.
  NSUInteger moving = TextExposureSamples(scene(at(0.2 - frame, 0)), scene(at(0.2, frame)), 1);
  assert(moving >= 24 && moving <= TextExposureSamplesMost);
  assert(TextExposureSamples(scene(at(1 - frame, 0)), scene(at(1, frame)), 1) == 0);
  uint8_t *blurred = ExposedCoverage(at(0.2, frame)), *sharp = ExposedCoverage(at(0.2, 0));
  Ink smear = InkBounds(blurred, 1920, 1080), crisp = InkBounds(sharp, 1920, 1080);
  assert(crisp.right - crisp.left + 12 < smear.right - smear.left && Partial(blurred) > 2 * Partial(sharp));
  free(blurred);
  free(sharp);
  uint8_t *held = ExposedCoverage(at(1, frame)), *heldSharp = ExposedCoverage(at(1, 0));
  assert(memcmp(held, heldSharp, 1920 * 1080) == 0);
  free(held);
  free(heldSharp);
}

// What a layer moves by itself it blurs within its own pass, with no samples
// of the frame: a label's tail drawing out smears while a held label draws
// exactly as it would sharp; the pen's writing and Write On's edge show, on
// average, between what they had written as the shutter opened and as it
// closed; and a glitch, which changes in steps, stays sharp.
static void testMovingLayersBlur(void) {
  TextState *(^state)(NSDictionary *, double, double) = ^TextState *(NSDictionary *json, double elapsed, double exposure) {
    return MakeState(@"Text", MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:json],
                     (TextTiming){elapsed, 4, {YES, YES}, exposure});
  };
  size_t (^differing)(TextState *, TextState *) = ^size_t(TextState *a, TextState *b) {
    uint8_t *one = ExposedCoverage(a), *two = ExposedCoverage(b);
    size_t count = 0;
    for (size_t i = 0; i < 1920 * 1080; ++i) count += abs((int)one[i] - (int)two[i]) > 3;
    free(one);
    free(two);
    return count;
  };
  double (^ink)(TextState *) = ^double(TextState *shown) {
    uint8_t *coverage = ExposedCoverage(shown);
    double total = 0;
    for (size_t i = 0; i < 1920 * 1080; ++i) total += coverage[i];
    free(coverage);
    return total;
  };
  const double frame = 1.0 / 30;
  NSDictionary *fade = @{@"property" : @"opacity", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0}, @{@"atMs" : @200, @"value" : @1} ]};
  NSDictionary *label = @{@"layers" : @[ @{@"shader" : @"label"} ], @"motion" : @{@"in" : @{@"whole" : @[ fade ]}}};
  TextScene *opened = [TextScene sceneWithState:state(label, 0.27 - frame, 0) frame:Frame.size];
  assert(TextExposureSamples(opened, [TextScene sceneWithState:state(label, 0.27, frame) frame:Frame.size], 1) == 0);
  assert(differing(state(label, 0.27, frame), state(label, 0.27, 0)) > 50);
  assert(differing(state(label, 2, frame), state(label, 2, 0)) == 0);
  NSArray *writers = @[
    @{@"layers" : @[ @{@"shader" : @"face"}, @{@"shader" : @"pen"} ]},
    @{@"layers" : @[ @{@"shader" : @"face"}, @{@"shader" : @"write"} ]},
  ];
  for (NSDictionary *writer in writers) {
    double before = ink(state(writer, 0.9 - frame, 0)), blurred = ink(state(writer, 0.9, frame)), after = ink(state(writer, 0.9, 0));
    assert(before < blurred && blurred < after);
  }
  NSDictionary *glitch = @{@"layers" : @[ @{@"shader" : @"face"}, @{@"shader" : @"glitch"} ]};
  assert(differing(state(glitch, 2, frame), state(glitch, 2, 0)) == 0);
}

// Smearing one render reaches as far as blending renders across the
// exposure does, along a word sliding sideways and one rising, so it smears
// the right way in both directions; off draws the frame sharp.
static void testSmearsMatchBlends(void) {
  TextState *(^at)(NSString *, NSString *, double) = ^TextState *(NSString *property, NSString *blur, double exposure) {
    TextLook *look = [TextLook lookWithJSONObject:@{
      @"motionBlur" : blur,
      @"motion" : @{@"in" : @{@"whole" : @[ @{@"property" : property, @"keyframes" : @[ @{@"atMs" : @0, @"value" : @-2}, @{@"atMs" : @400, @"value" : @0} ]} ]}}
    }];
    return MakeState(@"Slide", MakeStyle(@"Helvetica Neue", 108), At(Centre), look, (TextTiming){0.2, 3, {YES, YES}, exposure});
  };
  const double frame = 1.0 / 30;
  for (NSString *property in @[ @"offsetX", @"offsetY" ]) {
    uint8_t *smeared = ExposedCoverage(at(property, @"smear", frame)), *blended = ExposedCoverage(at(property, @"blend", frame));
    uint8_t *sharp = ExposedCoverage(at(property, @"smear", 0));
    Ink smear = InkBounds(smeared, 1920, 1080), blend = InkBounds(blended, 1920, 1080), crisp = InkBounds(sharp, 1920, 1080);
    assert(labs((long)smear.left - (long)blend.left) <= 3 && labs((long)smear.right - (long)blend.right) <= 3);
    assert(labs((long)smear.lowRow - (long)blend.lowRow) <= 3 && labs((long)smear.highRow - (long)blend.highRow) <= 3);
    assert(Partial(smeared) > 2 * Partial(sharp) && memcmp(&smear, &crisp, sizeof smear) != 0);
    free(smeared);
    free(blended);
    free(sharp);
  }
  uint8_t *off = ExposedCoverage(at(@"offsetX", @"off", frame)), *sharp = ExposedCoverage(at(@"offsetX", @"off", 0));
  assert(memcmp(off, sharp, 1920 * 1080) == 0);
  free(off);
  free(sharp);
}

// An extrusion running off one word towards the next moves with its own word
// while the next pops in: the second word grows from nearly nothing under the
// first word's long block, so much of that block lies nearer the second
// word's glyphs than its own. Everything but the second word and its own
// block is the first word's, which holds still, so it smears to the very
// colours it draws sharp.
static void testClaimedBlocksMoveWithTheirWord(void) {
  NSDictionary *pop = @{@"property" : @"scale", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0.05}, @{@"atMs" : @400, @"value" : @1} ]};
  TextLook *look = [TextLook lookWithJSONObject:@{
    @"layers" : @[ @{@"shader" : @"extrude", @"values" : @{@"uDepth" : @[ @1.2, @-0.3 ]}}, @{@"shader" : @"face"} ],
    @"words" : @{@"reveal" : @YES},
    @"motion" : @{@"words" : @{@"word" : @[ pop ]}},
    @"motionBlur" : @"smear"
  }];
  double second = TextWordSaidAt(1, 2, 4) + 0.03, frame = 1.0 / 30;
  TextState *(^at)(double) = ^TextState *(double exposure) {
    return MakeState(@"OO OO", MakeStyle(@"Helvetica Neue", 108), At(Centre), look, (TextTiming){second, 4, {YES, YES}, exposure});
  };
  TextState *sharpState = at(0);
  TextScene *scene = [TextScene sceneWithState:sharpState frame:Frame.size];
  CGRect glyphs = CGRectApplyAffineTransform(scene.layout.words[1].bounds,
                                             CGAffineTransformConcat([scene transformOfWord:1], scene.wholeTransform));
  // The second word's own smear reaches a little past it.
  CGRect popping = CGRectInset(CGRectUnion(glyphs, CGRectOffset(glyphs, 1.2 * 108, -0.3 * 108)), -24, -24);
  float *blurred = ExposedPixels(at(frame)), *sharp = ExposedPixels(sharpState);
  size_t differing = 0, inked = 0;
  for (size_t y = 0; y < 1080; ++y)
    for (size_t x = 0; x < 1920; ++x) {
      if (CGRectContainsPoint(popping, CGPointMake(x + 0.5, y + 0.5))) continue;
      const float *one = blurred + 4 * (y * 1920 + x), *two = sharp + 4 * (y * 1920 + x);
      BOOL differs = NO;
      for (int c = 0; c < 4; ++c) differs |= fabsf(one[c] - two[c]) > 0.01f;
      differing += differs;
      inked += two[3] > 0.5f;
    }
  assert(inked > 1000 && differing == 0);
  free(blurred);
  free(sharp);
}

int main(void) {
  @autoreleasepool {
    testMovingTextBlurs();
    testMovingLayersBlur();
    testSmearsMatchBlends();
    testClaimedBlocksMoveWithTheirWord();
    puts("MotionBlurTests passed");
  }
  return 0;
}
