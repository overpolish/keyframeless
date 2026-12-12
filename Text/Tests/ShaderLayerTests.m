/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Layers of one's own: a shader can move what the layers below drew, its
// controls arrive where the host says, a broken one is passed over, and
// what a built-in draws around a glyph fades with its word.
#import "SceneSupport.h"
#import "TextLookJSON.h"

static TextScene *LayersScene(NSString *text, NSArray *layers, TextTiming timing) {
  NSDictionary *json = @{@"layers" : layers};
  TextState *state = MakeState(text, MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:json], timing);
  return [TextScene sceneWithState:state frame:Frame.size];
}

static Ink SceneInk(TextScene *scene) {
  uint8_t *coverage = Paint(scene, Frame, Frame);
  Ink ink = InkBounds(coverage, 1920, 1080);
  free(coverage);
  return ink;
}

// A layer replaces what is below with its own picture, so it can move it.
static void testLayersCanMoveWhatIsBelow(void) {
  NSString *shift = @"void mainImage(out vec4 fragColor, in vec2 fragCoord) {\n"
                     "  fragColor = below(fragCoord - vec2(100.0, 0.0));\n"
                     "}\n";
  Ink face = SceneInk(LayersScene(@"Text", @[ @{@"shader" : @"face"} ], TextTimingStill));
  Ink moved = SceneInk(LayersScene(@"Text", @[ @{@"shader" : @"face"}, @{@"source" : shift} ], TextTimingStill));
  assert(Near((double)moved.left - face.left, 100, 1) && moved.lowRow == face.lowRow);
}

// A point arrives in frame pixels, its value in ems from the text box's
// centre; the clip's time arrives in seconds.
static void testControlsAndTimeArrive(void) {
  NSString *dot = @"// #point default=\"2,0\"\n"
                   "uniform vec2 uTip;\n"
                   "void mainImage(out vec4 fragColor, in vec2 fragCoord) {\n"
                   "  fragColor = vec4(iTime / 4.0) * step(distance(fragCoord, uTip), 6.0);\n"
                   "}\n";
  TextScene *scene = LayersScene(@"Text", @[ @{@"source" : dot} ], (TextTiming){1, 4, (TextMotionPlay){YES, YES}});
  float *pixels = Render(scene, Frame, Frame);
  CGRect box = scene.layout.box;
  int x = (int)(CGRectGetMidX(box) + 2 * 108), y = (int)CGRectGetMidY(box);
  assert(Near(PixelAt(pixels, x, y).w, 0.25, 0.01) && PixelAt(pixels, x + 10, y).w == 0);
  free(pixels);
  // A value stored on the layer moves it.
  NSDictionary *moved = @{@"source" : dot, @"values" : @{@"uTip" : @[ @0, @1 ]}};
  pixels = Render(LayersScene(@"Text", @[ moved ], (TextTiming){1, 4, (TextMotionPlay){YES, YES}}), Frame, Frame);
  assert(PixelAt(pixels, (int)CGRectGetMidX(box), (int)(CGRectGetMidY(box) + 108)).w > 0.2);
  free(pixels);
}

// A layer whose shader does not compile is passed over, leaving the rest.
static void testBrokenLayersArePassedOver(void) {
  uint8_t *face = Paint(LayersScene(@"Text", @[ @{@"shader" : @"face"} ], TextTimingStill), Frame, Frame);
  NSArray *layers = @[ @{@"shader" : @"face"}, @{@"source" : @"void mainImage(out vec4 c, in vec2 p) { c = nope; }"} ];
  uint8_t *withBroken = Paint(LayersScene(@"Text", layers, TextTimingStill), Frame, Frame);
  assert(!memcmp(face, withBroken, 1920 * 1080));
  free(face);
  free(withBroken);
}

// An outline takes the opacity of the word it surrounds, so it fades in with
// a word that fades in.
static void testOutlinesFadeWithTheirWord(void) {
  NSDictionary *outline = @{@"shader" : @"outline", @"values" : @{@"uWidth" : @0.1}};
  NSDictionary *json = @{
    @"layers" : @[ outline ],
    @"words" : @{@"reveal" : @YES},
    @"motion" : @{@"in" : @{@"word" : @[ @{@"property" : @"opacity", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0}, @{@"atMs" : @1000, @"value" : @1} ]} ]}}
  };
  TextState *state = MakeState(@"oo oo", MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:json],
                               (TextTiming){1.5, 2, (TextMotionPlay){YES, NO}});
  TextScene *scene = [TextScene sceneWithState:state frame:Frame.size];
  NSArray<TextWord *> *words = scene.layout.words;
  float *pixels = Render(scene, Frame, Frame);
  // Just left of each word, on its outline.
  float strongest[2] = {0, 0};
  for (int w = 0; w < 2; ++w)
    for (int x = (int)CGRectGetMinX(words[w].bounds) - 12; x < (int)CGRectGetMinX(words[w].bounds) + 4; ++x)
      strongest[w] = fmaxf(strongest[w], PixelAt(pixels, x, (int)CGRectGetMidY(words[w].bounds) - 20).w);
  assert(Near(strongest[0], 1, 0.02) && Near(strongest[1], 0.5, 0.06));
  free(pixels);
}

// Rendered into a linear output, Text's sRGB colours arrive as the same
// colours in linear light: the face's #ffcc00 green is 0.6 there, and a
// layer's colour control converts alike.
static void testColoursMeetTheOutputsSpace(void) {
  TextStyle *style = [[TextStyle alloc] initWithFontName:@"Helvetica Neue" size:108 colour:(TextColour){1, 0.8, 0, 1}];
  NSDictionary *json = @{@"layers" : @[ @{@"shader" : @"background", @"values" : @{@"uColor" : @"#ffcc00", @"uPadding" : @1}}, @{@"shader" : @"face"} ]};
  TextState *state = MakeState(@"Text", style, At(Centre), [TextLook lookWithJSONObject:json], TextTimingStill);
  TextScene *scene = [TextScene sceneWithState:state frame:Frame.size];
  CGColorSpaceRef linear = CGColorSpaceCreateWithName(kCGColorSpaceLinearSRGB);
  float *pixels = RenderIn(scene, Frame, Frame, linear);
  CGRect box = scene.layout.box;
  simd_float4 beside = PixelAt(pixels, (int)CGRectGetMinX(box) - 20, (int)CGRectGetMidY(box));
  assert(Near(beside.x, 1, 0.01) && Near(beside.y, 0.6038, 0.01) && Near(beside.w, 1, 0.01));
  free(pixels);
  pixels = Render(scene, Frame, Frame);
  assert(Near(PixelAt(pixels, (int)CGRectGetMinX(box) - 20, (int)CGRectGetMidY(box)).y, 0.8, 0.01));
  free(pixels);
  CGColorSpaceRelease(linear);
}

int main(void) {
  @autoreleasepool {
    testColoursMeetTheOutputsSpace();
    testLayersCanMoveWhatIsBelow();
    testControlsAndTimeArrive();
    testBrokenLayersArePassedOver();
    testOutlinesFadeWithTheirWord();
    puts("ShaderLayerTests passed");
  }
  return 0;
}
