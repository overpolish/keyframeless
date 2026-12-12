/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Following the words as they are said: the even pace, words coming on as
// said or going off as later ones are, and the marks on the said word (its
// colour, pill, underline and glow) where the render paints them.
#import "SceneSupport.h"
#import "TextLayers.h"
#import "TextLookJSON.h"

static const TextMotionPlay Both = {YES, YES};

static TextState *SpeechState(NSString *text, NSString *lookJSON, TextTiming timing) {
  return MakeState(text, MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONString:lookJSON], timing);
}

static TextScene *SpeechScene(NSString *text, NSString *lookJSON, TextTiming timing) {
  return [TextScene sceneWithState:SpeechState(text, lookJSON, timing) frame:Frame.size];
}

static TextLayers *SceneLayers(TextScene *scene, CGRect *region) {
  *region = TextMarkedRegion(scene, Frame.size, Frame, Frame);
  return [TextLayers layersForScene:scene frame:Frame.size image:Frame region:*region];
}

// A layer's ink in frame pixels, x from the frame's left and y up from its
// bottom, as the layout's boxes are.
static CGRect LayerInkRect(RSMaskLayer layer, CGRect region) {
  NSMutableData *packed = [NSMutableData dataWithLength:layer.mask.width * layer.mask.height];
  for (NSUInteger row = 0; row < layer.mask.height; ++row)
    memcpy((uint8_t *)packed.mutableBytes + row * layer.mask.width, layer.mask.coverage + row * layer.mask.bytesPerRow,
           layer.mask.width);
  Ink ink = InkBounds(packed.bytes, layer.mask.width, layer.mask.height);
  if (ink.empty) return CGRectNull;
  CGFloat x = CGRectGetMinX(region) + 960, y = CGRectGetMinY(region) + 540;
  return CGRectMake(x + ink.left, y + ink.lowRow, ink.right - ink.left + 1, ink.highRow - ink.lowRow + 1);
}

// The face's ink across the frame, in frame pixels.
static CGRect FaceInkRect(TextScene *scene) {
  uint8_t *pixels = Paint(scene, FacePaint, Frame, Frame);
  Ink ink = InkBounds(pixels, 1920, 1080);
  free(pixels);
  return ink.empty ? CGRectNull : CGRectMake(ink.left, ink.lowRow, ink.right - ink.left + 1, ink.highRow - ink.lowRow + 1);
}

// Words are said in turn at an even pace, the last staying said; with no
// time to say them in, the first is said and settled.
static void testWordsAreSaidEvenly(void) {
  assert(TextWordSaidAt(0, 4, 2) == 0 && TextWordSaidAt(3, 4, 2) == 1.5 && TextWordSaidAt(2, 4, 0) == 0);
  TextSaid said = TextSaidAt(1.1, 4, 2);
  assert(said.word == 2 && Near(said.since, 0.1, 1e-9));
  assert(TextSaidAt(0, 4, 2).word == 0 && TextSaidAt(9, 4, 2).word == 3);
  assert(TextSaidAt(1, 0, 2).word == NSNotFound);
  TextSaid still = TextSaidAt(0, 4, 0);
  assert(still.word == 0 && TextSaidSlideAt(still.since) == 1 && TextSaidFadeAt(still.since) == 1);
  assert(TextSaidSlideAt(0) == 0 && TextSaidSlideAt(TextSaidSlide / 2) > 0.5 && TextSaidFadeAt(TextSaidFade / 2) == 0.5);
}

// The words are said over the clip up to where its out motion starts, and
// only a look that marks the said word follows them.
static void testSpeechStopsWhereTheOutMotionStarts(void) {
  NSString *pill = @"{\"layers\": [{\"kind\": \"pill\"}, {\"kind\": \"face\"}], \"motion\": {\"out\": {\"whole\":"
                    " [{\"property\": \"opacity\", \"keyframes\": [{\"atMs\": 0, \"value\": 1}, {\"atMs\": 1000, \"value\": 0}]}]}}}";
  assert(SpeechScene(@"one two three", pill, (TextTiming){1.1, 4, Both}).said.word == 1);
  assert(SpeechScene(@"one two three", pill, (TextTiming){1.1, 4, (TextMotionPlay){YES, NO}}).said.word == 0);
  assert(SpeechScene(@"one two three", @"{}", (TextTiming){1.1, 4, Both}).said.word == NSNotFound);
}

// A pill sits behind the said word, padded past it, and slides from the word
// before; the word on it takes black, which reads on yellow.
static void testPillsSlideToTheSaidWord(void) {
  NSString *look = @"{\"layers\": [{\"kind\": \"pill\", \"padding\": 0.1}, {\"kind\": \"face\"}]}";
  TextState *settled = SpeechState(@"one two three", look, (TextTiming){1.5, 3, Both});
  TextScene *scene = [TextScene sceneWithState:settled frame:Frame.size];
  NSArray<TextWord *> *words = scene.layout.words;
  CGRect region;
  TextLayers *layers = SceneLayers(scene, &region);
  assert(layers.count == 3);
  CGRect pill = LayerInkRect(layers.layers[0], region), word = words[1].bounds;
  assert(Near(CGRectGetMinX(pill), CGRectGetMinX(word) - 10.8, 2) && Near(CGRectGetMaxX(pill), CGRectGetMaxX(word) + 10.8, 2));
  assert(layers.layers[1].colour.x == 1 && layers.layers[2].colour.x == 0 && layers.layers[2].colour.w == 1);
  CGRect said = LayerInkRect(layers.layers[2], region);
  assert(CGRectGetMinX(said) >= CGRectGetMinX(word) - 1 && CGRectGetMaxX(said) <= CGRectGetMaxX(word) + 1);
  TextScene *sliding = SpeechScene(@"one two three", look, (TextTiming){1 + TextSaidSlide / 2, 3, Both});
  CGRect moving = LayerInkRect(SceneLayers(sliding, &region).layers[0], region);
  assert(CGRectGetMinX(moving) > CGRectGetMinX(words[0].bounds) && CGRectGetMinX(moving) < CGRectGetMinX(pill) - 5);
}

// An underline runs under the said word at its distance below the baseline,
// as wide as the word.
static void testUnderlinesSitUnderTheSaidWord(void) {
  NSString *look = @"{\"layers\": [{\"kind\": \"underline\", \"width\": 0.08, \"distance\": 0.17}, {\"kind\": \"face\"}]}";
  TextScene *scene = SpeechScene(@"one two three", look, (TextTiming){2.5, 3, Both});
  CGRect region;
  CGRect line = LayerInkRect(SceneLayers(scene, &region).layers[0], region), word = scene.layout.words[2].bounds;
  assert(Near(CGRectGetMidY(line), scene.layout.lines[0].baseline.y - 0.17 * 108, 1.5));
  assert(Near(CGRectGetHeight(line), 0.08 * 108, 2));
  assert(Near(CGRectGetMinX(line), CGRectGetMinX(word), 1.5) && Near(CGRectGetMaxX(line), CGRectGetMaxX(word), 1.5));
}

// A said colour paints the said word as a mask of its own.
static void testSaidWordsTakeTheirColour(void) {
  TextScene *scene = SpeechScene(@"one two three", @"{\"words\": {\"color\": \"#00ff00\"}}", (TextTiming){0.2, 3, Both});
  CGRect region;
  TextLayers *layers = SceneLayers(scene, &region);
  assert(layers.count == 2 && layers.layers[1].colour.x == 0 && layers.layers[1].colour.y == 1);
  CGRect plain = LayerInkRect(layers.layers[0], region), said = LayerInkRect(layers.layers[1], region);
  assert(CGRectGetMaxX(said) <= CGRectGetMaxX(scene.layout.words[0].bounds) + 1 && CGRectGetMinX(plain) > CGRectGetMaxX(said));
}

// A word's glow comes up as it is said while the glow on the word before
// dies away, leaving the said word alone.
static void testWordGlowsHandOver(void) {
  NSString *look = @"{\"layers\": [{\"kind\": \"wordGlow\", \"radius\": 0.2}, {\"kind\": \"face\"}]}";
  CGRect region;
  TextScene *fading = SpeechScene(@"one two three", look, (TextTiming){1 + TextSaidFade / 2, 3, Both});
  NSArray<TextWord *> *words = fading.layout.words;
  CGRect both = LayerInkRect(SceneLayers(fading, &region).layers[0], region);
  assert(CGRectGetMinX(both) < CGRectGetMinX(words[0].bounds) && CGRectGetMaxX(both) > CGRectGetMaxX(words[1].bounds));
  TextScene *settled = SpeechScene(@"one two three", look, (TextTiming){1.5, 3, Both});
  CGRect alone = LayerInkRect(SceneLayers(settled, &region).layers[0], region);
  assert(CGRectGetMinX(alone) > CGRectGetMaxX(words[0].bounds) && CGRectGetMaxX(alone) < CGRectGetMinX(words[2].bounds));
}

// Revealed words come on as they are said, punctuation with its word, and
// with a few showing each goes off as the word that many after it is said. A
// still preview shows every word.
static void testRevealedWordsComeAndGo(void) {
  NSString *reveal = @"{\"words\": {\"reveal\": true}}";
  TextScene *first = SpeechScene(@"(one) two three", reveal, (TextTiming){0.5, 3, Both});
  NSArray<TextWord *> *words = first.layout.words;
  CGRect shown = FaceInkRect(first);
  assert(NSEqualRanges(words[0].range, NSMakeRange(0, 5)) && NSEqualRanges(words[1].range, NSMakeRange(6, 3)));
  // The box runs to the bracket's advance, a little past its ink.
  assert(CGRectGetMaxX(shown) <= CGRectGetMaxX(words[0].bounds) + 1 && CGRectGetMaxX(shown) > CGRectGetMaxX(words[0].bounds) - 12);
  NSString *latest = @"{\"words\": {\"reveal\": true, \"visible\": 1}}";
  CGRect last = FaceInkRect(SpeechScene(@"(one) two three", latest, (TextTiming){2.5, 3, Both}));
  assert(CGRectGetMinX(last) >= CGRectGetMinX(words[2].bounds) - 1);
  CGRect still = FaceInkRect(SpeechScene(@"(one) two three", latest, TextTimingStill));
  assert(CGRectGetMinX(still) < CGRectGetMaxX(words[0].bounds) && CGRectGetMaxX(still) > CGRectGetMinX(words[2].bounds));
  // Turning Animate In off shows every word from the start.
  CGRect allOn = FaceInkRect(SpeechScene(@"(one) two three", reveal, (TextTiming){0.5, 3, (TextMotionPlay){NO, YES}}));
  assert(CGRectGetMaxX(allOn) > CGRectGetMinX(words[2].bounds));
}

// The words settings and the marking layers keep what they set through JSON.
static void testWordsRoundTrip(void) {
  NSString *json = @"{\"words\": {\"reveal\": true, \"visible\": 3, \"color\": \"#4ade80\"}, \"layers\": ["
                    "{\"kind\": \"pill\", \"padding\": 0.3}, {\"kind\": \"underline\", \"width\": 0.1},"
                    " {\"kind\": \"wordGlow\", \"radius\": 0.5}, {\"kind\": \"face\"}]}";
  TextLook *look = [TextLook lookWithJSONString:[TextLook lookWithJSONString:json].JSONString];
  assert(look.words.reveal && look.words.visible == 3 && look.words.coloured && look.followsSpeech);
  assert(look.layers[0].kind == TextLayerPill && look.layers[0].padding == 0.3);
  assert(look.layers[1].kind == TextLayerUnderline && look.layers[1].width == 0.1 && look.layers[1].distance == 0.17);
  assert(look.layers[2].kind == TextLayerWordGlow && look.layers[2].radius == 0.5);
  assert(![TextLook lookWithJSONString:@"{}"].followsSpeech && ![TextLook plain].JSONObject[@"words"]);
  assert([TextLook lookWithJSONString:@"{\"words\": {\"visible\": 99}}"].words.visible == TextWordsVisibleLimit);
}

int main(void) {
  @autoreleasepool {
    testWordsAreSaidEvenly();
    testSpeechStopsWhereTheOutMotionStarts();
    testPillsSlideToTheSaidWord();
    testUnderlinesSitUnderTheSaidWord();
    testSaidWordsTakeTheirColour();
    testWordGlowsHandOver();
    testRevealedWordsComeAndGo();
    testWordsRoundTrip();
    puts("SpeechTests passed");
  }
  return 0;
}
