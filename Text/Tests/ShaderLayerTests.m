/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Layers of one's own: a shader can move what the layers below drew, its
// controls arrive where the host says, a broken one is passed over, and
// what a built-in draws around a glyph fades with its word.
#import "SceneSupport.h"
#import "TextInputs.h"
#import "TextLookJSON.h"
#import "TextMotionBlur.h"
#import "TextPreview.h"

static TextScene *LayersScene(NSString *text, NSArray *layers, TextTiming timing) {
  NSDictionary *json = @{@"layers" : layers};
  TextState *state = MakeState(text, MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:json], timing);
  return [TextScene sceneWithState:state frame:Frame.size];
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
  TextScene *scene = LayersScene(@"Text", @[ @{@"source" : dot} ], (TextTiming){1, 4, (TextMotionPlay){YES, YES}, 0});
  float *pixels = Render(scene, Frame, Frame);
  CGRect box = scene.layout.box;
  int x = (int)(CGRectGetMidX(box) + 2 * 108), y = (int)CGRectGetMidY(box);
  assert(Near(PixelAt(pixels, x, y).w, 0.25, 0.01) && PixelAt(pixels, x + 10, y).w == 0);
  free(pixels);
  // A value stored on the layer moves it.
  NSDictionary *moved = @{@"source" : dot, @"values" : @{@"uTip" : @[ @0, @1 ]}};
  pixels = Render(LayersScene(@"Text", @[ moved ], (TextTiming){1, 4, (TextMotionPlay){YES, YES}, 0}), Frame, Frame);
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
                               (TextTiming){1.5, 2, (TextMotionPlay){YES, NO}, 0});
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
  // A layer's motion scales the depth by its factor: none at the clip's
  // start, half way there at half its keyframes, the whole handle after.
  NSDictionary *growing = @{
    @"shader" : @"extrude",
    @"values" : @{@"uDepth" : @[ @0.5, @-0.5 ]},
    @"motion" : @{@"in" : @[ @{@"value" : @"uDepth", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0}, @{@"atMs" : @400, @"value" : @1} ]} ]}
  };
  NSArray *layers = @[ growing, @{@"shader" : @"face"} ];
  Ink flat = SceneInk(LayersScene(@"Text", layers, (TextTiming){0, 5, {YES, YES}, 0}));
  Ink half = SceneInk(LayersScene(@"Text", layers, (TextTiming){0.2, 5, {YES, YES}, 0}));
  Ink grown = SceneInk(LayersScene(@"Text", layers, (TextTiming){1, 5, {YES, YES}, 0}));
  assert(Near((double)flat.right, face.right, 1) && Near((double)flat.lowRow, face.lowRow, 1));
  assert(Near((double)half.right - face.right, 27, 3) && Near((double)grown.right - face.right, 54, 3));
}

// Words that come on as they are said grow their own blocks: as the second
// word comes on, the first word's block runs to the handle and the second's
// has not started; once both have landed, both blocks run to it.
static void testWordsGrowTheirOwnExtrusions(void) {
  NSDictionary *growing = @{
    @"shader" : @"extrude",
    @"values" : @{@"uDepth" : @[ @0.5, @-0.5 ]},
    @"motion" : @{@"in" : @[ @{@"value" : @"uDepth", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0}, @{@"atMs" : @400, @"value" : @1} ]} ]}
  };
  NSDictionary *json = @{@"layers" : @[ growing, @{@"shader" : @"face"} ], @"words" : @{@"reveal" : @YES}};
  NSDictionary *plain = @{@"layers" : @[ @{@"shader" : @"face"} ], @"words" : @{@"reveal" : @YES}};
  Ink (^at)(NSDictionary *, double) = ^Ink(NSDictionary *look, double seconds) {
    TextState *state = MakeState(@"Hi there", MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONObject:look],
                                 (TextTiming){seconds, 5, {YES, YES}, 0});
    return SceneInk([TextScene sceneWithState:state frame:Frame.size]);
  };
  double second = TextWordSaidAt(1, 2, 5) + 0.01;
  Ink face = at(plain, second), arriving = at(json, second), landed = at(json, second + 1);
  assert(Near((double)arriving.right, face.right, 3) && Near((double)face.lowRow - arriving.lowRow, 54, 3));
  assert(Near((double)landed.right - face.right, 54, 3) && Near((double)face.lowRow - landed.lowRow, 54, 3));
  // A look with Word by Word motion plays its layers' Word by Word tracks
  // instead: none on the block leaves every word's whole, and tracks of its
  // own grow each word's.
  NSArray *steady = @[ @{@"property" : @"scale", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @1}, @{@"atMs" : @10000, @"value" : @1} ]} ];
  NSMutableDictionary *own = [json mutableCopy], *ownPlain = [plain mutableCopy];
  own[@"motion"] = ownPlain[@"motion"] = @{@"words" : steady};
  Ink ownFace = at(ownPlain, second), whole = at(own, second);
  assert(Near((double)whole.right - ownFace.right, 54, 3));
  NSMutableDictionary *byWord = [growing mutableCopy];
  byWord[@"motion"] = @{@"words" : growing[@"motion"][@"in"]};
  own[@"layers"] = @[ byWord, @{@"shader" : @"face"} ];
  Ink grows = at(own, second);
  assert(Near((double)grows.right, ownFace.right, 3) && Near((double)ownFace.lowRow - grows.lowRow, 54, 3));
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
  Ink whole = at(TextTimingStill), arrived = at((TextTiming){0.2, 4, both, 0}), drawing = at((TextTiming){0.27, 4, both, 0});
  Ink out = at((TextTiming){1, 4, both, 0}), leaving = at((TextTiming){3.84, 4, both, 0});
  // The tail runs down from the box, so it reaches lower rows as it draws out.
  assert(arrived.lowRow > whole.lowRow + 60 && drawing.lowRow < arrived.lowRow - 10 && drawing.lowRow > whole.lowRow + 5);
  assert(Near((double)out.lowRow, whole.lowRow, 1) && leaving.lowRow > whole.lowRow + 60);
  // With the in motion off it is out from the start.
  assert(Near((double)at((TextTiming){0, 4, {NO, YES}, 0}).lowRow, whole.lowRow, 1));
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
                                 (TextTiming){elapsed, 4, {YES, YES}, 0});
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
                               (TextTiming){2.5, 4, {YES, YES}, 0});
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
  Ink whole = at(TextTimingStill), partway = at((TextTiming){0.4, 4, both, 0}), written = at((TextTiming){1.5, 4, both, 0});
  assert(!whole.empty && !partway.empty);
  assert(Near(partway.left, whole.left, 2) && partway.right < whole.right - 100);
  assert(Near(written.left, whole.left, 1) && Near(written.right, whole.right, 1));
  assert(at((TextTiming){0.02, 4, both, 0}).empty || at((TextTiming){0.02, 4, both, 0}).right < whole.left + 60);
  assert(Near(at((TextTiming){0.4, 4, {NO, YES}, 0}).right, whole.right, 1));
}

// The coverage of `state` rendered with motion blur over a 1920 by 1080 frame.
static uint8_t *ExposedCoverage(TextState *state) {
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

// The colour a whole-frame render leaves at (x, y), the frame's bottom row 0,
// drawn over `backdrop` as the layers see it.
static simd_float4 BackdropPixel(TextState *state, TextBackdrop *backdrop, int x, int y) {
  RSMetal *metal = TestMetal();
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Float
                                                                                       width:1920
                                                                                      height:1080
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageRenderTarget;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> output = [metal.device newTextureWithDescriptor:descriptor];
  assert(TextRenderExposed(state, Frame.size, Frame, Frame, metal, output, backdrop, NULL));
  float pixel[4];
  [output getBytes:pixel bytesPerRow:sizeof pixel fromRegion:MTLRegionMake2D((NSUInteger)x, (NSUInteger)y, 1, 1) mipmapLevel:0];
  return (simd_float4){pixel[0], pixel[1], pixel[2], pixel[3]};
}

// A layer reads the picture under the title the right way up, and says when
// there is none; a preview of such a look shows a sample picture behind it,
// while one of a look that ignores it stays clear.
static void testLayersSampleTheBackdrop(void) {
  RSMetal *metal = TestMetal();
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Float
                                                                                       width:192
                                                                                      height:108
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageShaderRead;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> picture = [metal.device newTextureWithDescriptor:descriptor];
  float *colours = calloc(192 * 108 * 4, sizeof(float));
  for (int y = 0; y < 108; ++y)
    for (int x = 0; x < 192; ++x) {
      float *pixel = colours + 4 * (y * 192 + x);
      pixel[y < 54 ? 2 : 0] = 1;
      pixel[3] = 1;
    }
  [picture replaceRegion:MTLRegionMake2D(0, 0, 192, 108) mipmapLevel:0 withBytes:colours bytesPerRow:192 * 16];
  free(colours);
  TextBackdrop *backdrop = [TextBackdrop backdropWithTexture:picture frame:CGRectMake(0, 0, 1920, 1080)];
  NSString *copy = @"// #wholeframe\nvoid mainImage(out vec4 c, in vec2 p) { c = iHasBackdrop ? backdrop(p) : vec4(0.0, 1.0, 0.0, 1.0); }\n";
  TextLook *look = [TextLook lookWithJSONObject:@{@"layers" : @[ @{@"source" : copy} ]}];
  assert(TextLookReadsBackdrop(look) && !TextLookReadsBackdrop([TextLook plain]));
  TextState *state = MakeState(@"Text", MakeStyle(@"Helvetica Neue", 108), At(Centre), look, TextTimingStill);
  simd_float4 top = BackdropPixel(state, backdrop, 100, 1000), bottom = BackdropPixel(state, backdrop, 100, 80);
  assert(Near(top.x, 1, 1e-3) && Near(top.z, 0, 1e-3) && Near(bottom.z, 1, 1e-3) && Near(bottom.x, 0, 1e-3));
  assert(Near(BackdropPixel(state, nil, 100, 1000).y, 1, 1e-3));
  // Previews: the corner of a backdrop look is the sample picture, opaque.
  CGImageRef sampled = TextPreviewCreateImage(state, Frame.size, CGSizeMake(192, 108));
  CGImageRef plain = TextPreviewCreateImage(MakeState(@"Text", MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook plain],
                                                      TextTimingStill),
                                            Frame.size, CGSizeMake(192, 108));
  uint8_t corner[4], clear[4];
  CGContextRef context = CGBitmapContextCreate(corner, 1, 1, 8, 4, CGImageGetColorSpace(sampled), (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
  CGContextDrawImage(context, CGRectMake(0, 0, 192, 108), sampled);
  CGContextRelease(context);
  context = CGBitmapContextCreate(clear, 1, 1, 8, 4, CGImageGetColorSpace(plain), (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
  CGContextDrawImage(context, CGRectMake(0, 0, 192, 108), plain);
  CGContextRelease(context);
  assert(corner[3] == 255 && clear[3] == 0);
  CGImageRelease(sampled);
  CGImageRelease(plain);
}

// The distance to the type is signed: deepest at a stroke's middle, about half
// its width in, small just inside the edge, and positive outside.
static void testTextDistancesAreSigned(void) {
  NSString *measure = @"// #wholeframe\nvoid mainImage(out vec4 c, in vec2 p) { float d = textDistance(p);"
                      @" c = vec4(max(-d, 0.0), max(d, 0.0), 0.0, 1.0); }\n";
  TextLook *look = [TextLook lookWithJSONObject:@{@"layers" : @[ @{@"source" : measure} ]}];
  // Big type measures its distances at a fraction of the frame's pixels, two
  // and five frame pixels to one here, and keeps its edge in place.
  for (NSNumber *size in @[ @400, @900 ]) {
    TextState *state = MakeState(@"I", MakeStyle(@"Helvetica Neue", size.doubleValue), At(Centre), look, TextTimingStill);
    CGRect stem = [TextScene sceneWithState:state frame:Frame.size].layout.words[0].bounds;
    int middle = (int)CGRectGetMidY(stem);
    Ink ink = SceneInk([TextScene sceneWithState:MakeState(@"I", MakeStyle(@"Helvetica Neue", size.doubleValue), At(Centre),
                                                           [TextLook plain], TextTimingStill)
                                           frame:Frame.size]);
    int centre = (int)(ink.left + ink.right) / 2, width = (int)(ink.right - ink.left);
    simd_float4 deep = BackdropPixel(state, nil, centre, middle), shallow = BackdropPixel(state, nil, (int)ink.left + 3, middle);
    simd_float4 outside = BackdropPixel(state, nil, (int)ink.left - 20, middle);
    assert(Near(deep.x, width / 2.0, 3) && deep.y == 0);
    assert(shallow.x > 1 && shallow.x < 4.5 && outside.x == 0 && Near(outside.y, 20, 2));
  }
}

// The whole text's pose moves what every layer draws alike whether its glyph
// inputs are drawn at rest and read through the pose, as an even scale and
// turn allows, or drawn posed, as a turn about an axis needs: a tenth of a
// degree about x is too little to see but forces the posed way. Glyphs drawn
// turned antialias a little differently from glyphs drawn upright and read
// turned, so the two match in where the ink sits and how much there is, not
// pixel for pixel.
static void testWholePoseReadsInputsAtRest(void) {
  NSDictionary *(^posed)(double) = ^NSDictionary *(double tilt) {
    NSArray *tracks = @[
      @{@"property" : @"scale", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0.9}, @{@"atMs" : @10000, @"value" : @0.9} ]},
      @{@"property" : @"rotate", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @12}, @{@"atMs" : @10000, @"value" : @12} ]},
      @{@"property" : @"offsetX", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0.6}, @{@"atMs" : @10000, @"value" : @0.6} ]},
      @{@"property" : @"rotateX", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @(tilt)}, @{@"atMs" : @10000, @"value" : @(tilt)} ]}
    ];
    return @{
      @"layers" : @[ @{@"shader" : @"glow"}, @{@"shader" : @"outline", @"values" : @{@"uWidth" : @0.06}}, @{@"shader" : @"face"} ],
      @"motion" : @{@"in" : @{@"whole" : tracks, @"word" : @[]}, @"out" : @{@"whole" : @[], @"word" : @[]}}
    };
  };
  TextTiming partway = {1, 5, {YES, YES}, 0};
  TextScene *atRest = [TextScene sceneWithState:MakeState(@"Text", MakeStyle(@"Helvetica Neue", 108), At(Centre),
                                                          [TextLook lookWithJSONObject:posed(0)], partway)
                                          frame:Frame.size];
  TextScene *drawnPosed = [TextScene sceneWithState:MakeState(@"Text", MakeStyle(@"Helvetica Neue", 108), At(Centre),
                                                              [TextLook lookWithJSONObject:posed(0.1)], partway)
                                              frame:Frame.size];
  assert(CGAffineTransformIsIdentity(atRest.inputTransform) && !CGAffineTransformIsIdentity(drawnPosed.inputTransform));
  float *renders[2] = {Render(atRest, Frame, Frame), Render(drawnPosed, Frame, Frame)};
  double mass[2] = {0, 0}, x[2] = {0, 0}, y[2] = {0, 0};
  for (int k = 0; k < 2; ++k) {
    for (size_t row = 0; row < 1080; ++row)
      for (size_t column = 0; column < 1920; ++column) {
        float alpha = renders[k][(row * 1920 + column) * 4 + 3];
        mass[k] += alpha;
        x[k] += alpha * column;
        y[k] += alpha * row;
      }
    free(renders[k]);
  }
  assert(mass[1] > 1000 && fabs(mass[0] - mass[1]) < 0.05 * mass[1]);
  assert(Near(x[0] / mass[0], x[1] / mass[1], 0.5) && Near(y[0] / mass[0], y[1] / mass[1], 0.5));
}

int main(void) {
  @autoreleasepool {
    testWordsAreTold();
    testExtrusionsRunToTheirHandle();
    testWordsGrowTheirOwnExtrusions();
    testLabelTailsDrawOutAndBack();
    testPaddingGrowsTheBox();
    testStillFramesShareTheirInputs();
    testLayersRunNearTheTextUnlessWholeFrame();
    testIdleReleasesKeptInputs();
    testWritingRevealsInReadingOrder();
    testColoursMeetTheOutputsSpace();
    testLayersCanMoveWhatIsBelow();
    testControlsAndTimeArrive();
    testBrokenLayersArePassedOver();
    testOutlinesFadeWithTheirWord();
    testMovingTextBlurs();
    testMovingLayersBlur();
    testSmearsMatchBlends();
    testLayersSampleTheBackdrop();
    testTextDistancesAreSigned();
    testWholePoseReadsInputsAtRest();
    puts("ShaderLayerTests passed");
  }
  return 0;
}
