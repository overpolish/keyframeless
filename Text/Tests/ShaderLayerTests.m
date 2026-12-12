/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Layers of one's own: a shader can move what the layers below drew, its
// controls arrive where the host says, a broken one is passed over, and
// what a built-in draws around a glyph fades with its word.
#import "SceneSupport.h"
#import "TextFonts.h"
#import "TextInputs.h"
#import "TextLookJSON.h"
#import "TextStrokeFont.h"
#import "TextStrokes.h"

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

// The layers work in linear light: Text's sRGB colours, the face's and a
// layer's colour control alike, arrive decoded, #ffcc00's green as 0.6.
static void testColoursMeetTheOutputsSpace(void) {
  TextStyle *style = [[TextStyle alloc] initWithFontName:@"Helvetica Neue" size:108 colour:(TextColour){1, 0.8, 0, 1}];
  NSDictionary *json = @{@"layers" : @[ @{@"shader" : @"background", @"values" : @{@"uColor" : @"#ffcc00", @"uPadding" : @1}}, @{@"shader" : @"face"} ]};
  TextState *state = MakeState(@"Text", style, At(Centre), [TextLook lookWithJSONObject:json], TextTimingStill);
  TextScene *scene = [TextScene sceneWithState:state frame:Frame.size];
  float *pixels = Render(scene, Frame, Frame);
  CGRect box = scene.layout.box;
  simd_float4 beside = PixelAt(pixels, (int)CGRectGetMinX(box) - 20, (int)CGRectGetMidY(box));
  assert(Near(beside.x, 1, 0.01) && Near(beside.y, 0.6038, 0.01) && Near(beside.w, 1, 0.01));
  free(pixels);
}

// textWord names the word under a pixel, -1 between words, as the same
// index the layout gives the word.
static void testWordsAreTold(void) {
  NSString *second = @"void mainImage(out vec4 fragColor, in vec2 fragCoord) {\n"
                      "  int word = textWord(fragCoord);\n"
                      "  fragColor = word == 1 ? vec4(1.0) : word == 0 ? vec4(0.0, 0.0, 0.0, 0.5) : vec4(0.0);\n"
                      "}\n";
  TextScene *scene = LayersScene(@"oo oo", @[ @{@"source" : second} ], TextTimingStill);
  TextScene *plain = LayersScene(@"oo oo", @[ @{@"shader" : @"face"} ], TextTimingStill);
  uint8_t *coverage = Paint(plain, Frame, Frame);
  float *pixels = Render(scene, Frame, Frame);
  NSArray<TextWord *> *words = scene.layout.words;
  float seen[2] = {-1, -1};
  for (int w = 0; w < 2; ++w)
    for (int x = (int)CGRectGetMinX(words[w].bounds); x < (int)CGRectGetMaxX(words[w].bounds) && seen[w] < 0; ++x) {
      int y = (int)CGRectGetMidY(words[w].bounds) - 10;
      if (coverage[y * 1920 + x] == 255) seen[w] = PixelAt(pixels, x, y).w;
    }
  assert(seen[0] == 0.5f && seen[1] == 1);
  assert(PixelAt(pixels, (int)(CGRectGetMaxX(words[0].bounds) + CGRectGetMinX(words[1].bounds)) / 2, (int)CGRectGetMidY(words[0].bounds)).w == 0);
  free(coverage);
  free(pixels);
}

// Extrude's block runs from the type towards its handle.
static void testExtrusionsRunToTheirHandle(void) {
  Ink face = SceneInk(LayersScene(@"Text", @[ @{@"shader" : @"face"} ], TextTimingStill));
  NSDictionary *block = @{@"shader" : @"extrude", @"values" : @{@"uDepth" : @[ @0.5, @-0.5 ]}};
  Ink extruded = SceneInk(LayersScene(@"Text", @[ block, @{@"shader" : @"face"} ], TextTimingStill));
  assert(Near((double)extruded.right - face.right, 54, 3) && Near((double)face.lowRow - extruded.lowRow, 54, 3));
  assert(extruded.left == face.left && extruded.highRow == face.highRow);
}

// Label's tail draws out of the box once the text has arrived, reaches its
// tip, and draws back in before the text leaves; a still shows it whole.
static void testLabelTailsDrawOutAndBack(void) {
  NSDictionary *fade = @{@"property" : @"opacity", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0}, @{@"atMs" : @200, @"value" : @1} ]};
  NSDictionary *leave = @{@"property" : @"opacity", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @1}, @{@"atMs" : @150, @"value" : @0} ]};
  NSDictionary *json = @{
    @"layers" : @[ @{@"shader" : @"label"} ],
    @"motion" : @{@"in" : @{@"whole" : @[ fade ]}, @"out" : @{@"whole" : @[ leave ]}}
  };
  Ink (^at)(TextTiming) = ^Ink(TextTiming timing) {
    TextState *state = MakeState(@"Text", MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:json], timing);
    return SceneInk([TextScene sceneWithState:state frame:Frame.size]);
  };
  TextMotionPlay both = {YES, YES};
  Ink whole = at(TextTimingStill), arrived = at((TextTiming){0.2, 4, both}), drawing = at((TextTiming){0.27, 4, both});
  Ink out = at((TextTiming){1, 4, both}), leaving = at((TextTiming){3.84, 4, both});
  // The tail runs down from the box, so it reaches lower rows as it draws out.
  assert(arrived.lowRow > whole.lowRow + 60 && drawing.lowRow < arrived.lowRow - 10 && drawing.lowRow > whole.lowRow + 5);
  assert(Near((double)out.lowRow, whole.lowRow, 1) && leaving.lowRow > whole.lowRow + 60);
  // With the in motion off it is out from the start.
  assert(Near((double)at((TextTiming){0, 4, {NO, YES}}).lowRow, whole.lowRow, 1));
}

// The control's box holds a background drawn around the text: its padding
// counts, Label's too, and a shadow's does not.
static void testPaddingGrowsTheBox(void) {
  NSDictionary *background = @{@"shader" : @"background", @"values" : @{@"uPadding" : @0.4, @"uRadius" : @0, @"uColor" : @"#ffffffff"}};
  TextScene *scene = LayersScene(@"Text", @[ background ], TextTimingStill);
  CGRect padded = TextPaddedBox(scene.state, scene.layout);
  Ink ink = SceneInk(scene);
  assert(Near(ink.left, CGRectGetMinX(padded), 2) && Near(ink.right + 1, CGRectGetMaxX(padded), 2));
  assert(Near(ink.lowRow, CGRectGetMinY(padded), 2) && Near(ink.highRow + 1, CGRectGetMaxY(padded), 2));
  assert(LayersScene(@"Text", @[ @{@"shader" : @"label"} ], TextTimingStill).state.look.boxPadding == (CGFloat)0.3f);
  assert(LayersScene(@"Text", @[ @{@"shader" : @"shadow"}, @{@"shader" : @"face"} ], TextTimingStill).state.look.boxPadding == 0);
}

// Frames that hold still share their glyph inputs once the GPU has measured
// them, a frame drawn from kept inputs matches one drawn fresh, and words
// still moving get inputs of their own.
static void testStillFramesShareTheirInputs(void) {
  NSDictionary *rise = @{@"property" : @"offsetY", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @-1}, @{@"atMs" : @400, @"value" : @0} ]};
  NSDictionary *json = @{@"layers" : @[ @{@"shader" : @"outline"}, @{@"shader" : @"face"} ], @"motion" : @{@"in" : @{@"word" : @[ rise ]}}};
  TextScene *(^at)(double) = ^TextScene *(double elapsed) {
    TextState *state = MakeState(@"Hold still", MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:json],
                                 (TextTiming){elapsed, 4, {YES, YES}});
    return [TextScene sceneWithState:state frame:Frame.size];
  };
  RSMetal *metal = TestMetal();
  BOOL fresh = NO;
  // Seen once, the inputs are drawn and not kept; seen again, they are kept.
  TextInputs *(^draw)(double) = ^TextInputs *(double elapsed) {
    BOOL drawnFresh = NO;
    id<MTLCommandBuffer> commands = [metal.queue commandBuffer];
    TextInputs *inputs = TextInputsFor(at(elapsed), Frame.size, Frame, Frame, metal, commands, YES, NO, NO, &drawnFresh);
    assert(inputs && drawnFresh);
    [commands commit];
    [commands waitUntilCompleted];
    TextInputsKeep(inputs);
    return inputs;
  };
  TextInputs *once = draw(2), *first = draw(2.2);
  assert(once != first);
  TextInputs *later = TextInputsFor(at(3), Frame.size, Frame, Frame, metal, [metal.queue commandBuffer], YES, NO, NO, &fresh);
  assert(later == first && !fresh);
  TextInputs *moving = TextInputsFor(at(0.1), Frame.size, Frame, Frame, metal, [metal.queue commandBuffer], YES, NO, NO, &fresh);
  assert(moving != first && fresh);
  // The first two renders of a text not seen before draw its inputs, keeping
  // them the second time; the third uses the kept ones, and all give the same
  // picture.
  TextState *other = MakeState(@"Kept inputs", MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:json],
                               (TextTiming){2.5, 4, {YES, YES}});
  TextScene *scene = [TextScene sceneWithState:other frame:Frame.size];
  free(Render(scene, Frame, Frame));
  float *drawn = Render(scene, Frame, Frame), *kept = Render(scene, Frame, Frame);
  assert(memcmp(drawn, kept, 1920 * 1080 * 4 * sizeof(float)) == 0);
  free(drawn);
  free(kept);
}

// Layers run within reach of the text, so a shader that fills everything
// leaves the frame's far corner clear, unless it says it draws across the
// whole frame.
static void testLayersRunNearTheTextUnlessWholeFrame(void) {
  NSString *fill = @"void mainImage(out vec4 fragColor, in vec2 fragCoord) { fragColor = vec4(0.0, 0.0, 0.0, 1.0); }\n";
  NSString *whole = [@"// #wholeframe\n" stringByAppendingString:fill];
  float *near = Render(LayersScene(@"Text", @[ @{@"source" : fill} ], TextTimingStill), Frame, Frame);
  float *everywhere = Render(LayersScene(@"Text", @[ @{@"source" : whole} ], TextTimingStill), Frame, Frame);
  assert(PixelAt(near, 960, 540).w == 1 && PixelAt(near, 5, 5).w == 0 && PixelAt(near, 1910, 1070).w == 0);
  assert(PixelAt(everywhere, 5, 5).w == 1 && PixelAt(everywhere, 1910, 1070).w == 1);
  free(near);
  free(everywhere);
}

// Kept inputs go once nothing has been drawn for a few seconds, so an idle
// title holds no memory: the same still frame is then drawn fresh.
static void testIdleReleasesKeptInputs(void) {
  TextState *state = MakeState(@"Idle text", MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook plain], TextTimingStill);
  TextScene *scene = [TextScene sceneWithState:state frame:Frame.size];
  free(Render(scene, Frame, Frame));
  free(Render(scene, Frame, Frame));
  RSMetal *metal = TestMetal();
  BOOL fresh = YES;
  TextInputsFor(scene, Frame.size, Frame, Frame, metal, [metal.queue commandBuffer], NO, NO, NO, &fresh);
  assert(!fresh);
  sleep(8);
  TextInputsFor(scene, Frame.size, Frame, Frame, metal, [metal.queue commandBuffer], NO, NO, NO, &fresh);
  assert(fresh);
}

// Write On reveals the text along its line in reading order: partway through
// the left of it shows and the right does not yet; once written, and on a
// still, all of it shows.
static void testWritingRevealsInReadingOrder(void) {
  NSDictionary *json = @{@"layers" : @[ @{@"shader" : @"face"}, @{@"shader" : @"write", @"values" : @{@"uWriteTime" : @1}} ]};
  Ink (^at)(TextTiming) = ^Ink(TextTiming timing) {
    TextState *state = MakeState(@"Written in", MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:json], timing);
    return SceneInk([TextScene sceneWithState:state frame:Frame.size]);
  };
  TextMotionPlay both = {YES, YES};
  Ink whole = at(TextTimingStill), partway = at((TextTiming){0.4, 4, both}), written = at((TextTiming){1.5, 4, both});
  assert(!whole.empty && !partway.empty);
  assert(Near(partway.left, whole.left, 2) && partway.right < whole.right - 100);
  assert(Near(written.left, whole.left, 1) && Near(written.right, whole.right, 1));
  assert(at((TextTiming){0.02, 4, both}).empty || at((TextTiming){0.02, 4, both}).right < whole.left + 60);
  assert(Near(at((TextTiming){0.4, 4, {NO, YES}}).right, whole.right, 1));
}

// EMS Allure's strokes register under its family, beside the font built
// from them, drawn as smooth curves; drawn for a title, the pen's progress
// runs left to right through the text; the Pen layer writes the strokes in
// that order, whole on a still, inside the layout box, thin along its nib's
// edge and full across it; and a font without strokes gives nothing to draw.
static void testPenWritesAlongTheStrokes(void) {
  TextRegisterFontsInDirectory([NSURL fileURLWithPath:@(getenv("KF_FONTS"))]);
  TextStrokeFont *strokes = [TextStrokeFont strokeFontForFamily:@"EMS Allure"];
  assert(strokes && strokes.unitsPerEm == 1000 && ![TextStrokeFont strokeFontForFamily:@"Helvetica"]);
  NSData *round = [strokes strokesForCharacter:@"O"].firstObject;
  const CGPoint *o = round.bytes;
  NSUInteger points = round.length / sizeof(CGPoint);
  double sharpest = 0;
  for (NSUInteger i = 1; i + 1 < points; ++i) {
    CGPoint u = CGPointMake(o[i].x - o[i - 1].x, o[i].y - o[i - 1].y), w = CGPointMake(o[i + 1].x - o[i].x, o[i + 1].y - o[i].y);
    sharpest = MAX(sharpest, fabs(atan2(u.x * w.y - u.y * w.x, u.x * w.x + u.y * w.y)));
  }
  assert(points > 100 && sharpest < 12 * M_PI / 180);
  TextScene *(^scene)(NSString *, NSString *, NSDictionary *, TextTiming) =
      ^TextScene *(NSString *text, NSString *font, NSDictionary *values, TextTiming timing) {
        NSMutableDictionary *all = [@{@"uWriteTime" : @1} mutableCopy];
        [all addEntriesFromDictionary:values];
        NSDictionary *json = @{@"layers" : @[ @{@"shader" : @"pen", @"values" : all} ]};
        return [TextScene sceneWithState:MakeState(text, MakeStyle(font, 200), At(Centre), [TextLook lookWithJSONObject:json], timing)
                                   frame:Frame.size];
      };
  TextScene *still = scene(@"Hello there", @"EMSAllure-Regular", @{}, TextTimingStill);
  // The region is in the host's pixels, where the frame starts at Frame's corner.
  CGRect region = CGRectIntegral(CGRectOffset(CGRectInset(still.glyphBounds, -40, -40), CGRectGetMinX(Frame), CGRectGetMinY(Frame)));
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region);
  NSMutableData *thin = [NSMutableData dataWithLength:width * height], *along = [NSMutableData dataWithLength:width * height * 2];
  NSMutableData *heading = [NSMutableData dataWithLength:width * height * 2];
  assert(TextRasterizeStrokes(still, Frame.size, Frame, region, thin.mutableBytes, along.mutableBytes, heading.mutableBytes));
  const uint8_t *covered = thin.bytes;
  const uint16_t *progress = along.bytes;
  double left = 0, right = 0;
  size_t leftCount = 0, rightCount = 0;
  for (size_t y = 0; y < height; ++y)
    for (size_t x = 0; x < width; ++x) {
      if (covered[y * width + x] < 128 || !progress[y * width + x]) continue;
      if (x < width / 3) left += progress[y * width + x], ++leftCount;
      if (x > 2 * width / 3) right += progress[y * width + x], ++rightCount;
    }
  assert(leftCount && rightCount && left / leftCount < 20000 && right / rightCount > 45000);
  Ink whole = SceneInk(still), partway = SceneInk(scene(@"Hello there", @"EMSAllure-Regular", @{}, (TextTiming){0.4, 4, {YES, YES}}));
  assert(!whole.empty && !partway.empty && Near(partway.left, whole.left, 30) && partway.right < whole.right - 150);
  // Frame space starts at the frame's bottom-left corner, as the buffer does;
  // the pen's soft edge may reach a pixel past the outline.
  TextScene *descending = scene(@"Open pen", @"EMSAllure-Regular", @{}, TextTimingStill);
  Ink written = SceneInk(descending);
  CGRect box = descending.layout.box;
  assert(!written.empty && written.left + 2 >= CGRectGetMinX(box) && written.right <= CGRectGetMaxX(box) + 2);
  assert(written.lowRow + 2 >= CGRectGetMinY(box) && written.highRow <= CGRectGetMaxY(box) + 2);
  // The hyphen, a level stroke, sits in the middle of "o-o".
  size_t (^thickness)(double) = ^size_t(double nib) {
    TextScene *level = scene(@"o-o", @"EMSAllure-Regular", @{@"uNibAngle" : @(nib)}, TextTimingStill);
    Ink ink = SceneInk(level);
    uint8_t *coverage = Paint(level, Frame, Frame);
    size_t middle = (ink.left + ink.right) / 2, inked = 0;
    for (size_t row = 0; row < 1080; ++row) inked += coverage[row * 1920 + middle] > 128;
    free(coverage);
    return inked;
  };
  size_t flat = thickness(0), upright = thickness(90);
  assert(flat > 0 && flat < upright * 2 / 3);
  assert(SceneInk(scene(@"Hello there", @"Helvetica Neue", @{}, TextTimingStill)).empty);
}

int main(void) {
  @autoreleasepool {
    testWordsAreTold();
    testExtrusionsRunToTheirHandle();
    testLabelTailsDrawOutAndBack();
    testPaddingGrowsTheBox();
    testStillFramesShareTheirInputs();
    testLayersRunNearTheTextUnlessWholeFrame();
    testIdleReleasesKeptInputs();
    testWritingRevealsInReadingOrder();
    testPenWritesAlongTheStrokes();
    testColoursMeetTheOutputsSpace();
    testLayersCanMoveWhatIsBelow();
    testControlsAndTimeArrive();
    testBrokenLayersArePassedOver();
    testOutlinesFadeWithTheirWord();
    puts("ShaderLayerTests passed");
  }
  return 0;
}
