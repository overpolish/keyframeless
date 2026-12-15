/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Following the words as they are said: the even pace, words coming on as
// said or going off as later ones are, and the marks on the said word (its
// colour, pill, underline and glow) where the render paints them.
#import "SceneSupport.h"
#import "TextTemplate.h"
#import "TextMotionBlur.h"
#import "TextLookJSON.h"

static const TextMotionPlay Both = {YES, YES};

static TextState *SpeechState(NSString *text, NSString *lookJSON, TextTiming timing) {
  return MakeState(text, MakeStyle(@"Helvetica Neue", 108), At(Centre), [TextLook lookWithJSONString:lookJSON], timing);
}

static TextScene *SpeechScene(NSString *text, NSString *lookJSON, TextTiming timing) {
  return [TextScene sceneWithState:SpeechState(text, lookJSON, timing) frame:Frame.size];
}

// Where a render has ink, in frame pixels, x from the frame's left and y up
// from its bottom, as the layout's boxes are.
static CGRect InkRect(TextScene *scene) {
  uint8_t *pixels = Paint(scene, Frame, Frame);
  Ink ink = InkBounds(pixels, 1920, 1080);
  free(pixels);
  return ink.empty ? CGRectNull : CGRectMake(ink.left, ink.lowRow, ink.right - ink.left + 1, ink.highRow - ink.lowRow + 1);
}

// The colour at a pixel the plain face covers fully, inside `box`.
static simd_float4 SolidColour(TextScene *scene, TextScene *plain, CGRect box) {
  uint8_t *coverage = Paint(plain, Frame, Frame);
  float *pixels = Render(scene, Frame, Frame);
  for (int y = (int)CGRectGetMinY(box); y < (int)CGRectGetMaxY(box); ++y)
    for (int x = (int)CGRectGetMinX(box); x < (int)CGRectGetMaxX(box); ++x)
      if (coverage[y * 1920 + x] == 255 && coverage[y * 1920 + x + 2] == 255 && coverage[(y + 2) * 1920 + x] == 255) {
        simd_float4 colour = PixelAt(pixels, x + 1, y + 1);
        free(coverage);
        free(pixels);
        return colour;
      }
  assert(!"no solid pixel");
  return 0;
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
  assert(still.word == 0 && isinf(still.since));
}

// The words are said over the clip up to where its out motion starts, and
// only a look that marks the said word follows them.
static void testSpeechStopsWhereTheOutMotionStarts(void) {
  NSString *pill = @"{\"layers\": [{\"shader\": \"pill\"}, {\"shader\": \"face\"}], \"motion\": {\"out\": {\"whole\":"
                    " [{\"property\": \"opacity\", \"keyframes\": [{\"atMs\": 0, \"value\": 1}, {\"atMs\": 1000, \"value\": 0}]}]}}}";
  assert(SpeechScene(@"one two three", pill, (TextTiming){1.1, 4, Both, 0}).said.word == 1);
  assert(SpeechScene(@"one two three", pill, (TextTiming){1.1, 4, (TextMotionPlay){YES, NO}, 0}).said.word == 0);
  assert(SpeechScene(@"one two three", @"{}", (TextTiming){1.1, 4, Both, 0}).said.word == NSNotFound);
}

// A pill sits over the said word, padded past it, and slides from the word
// before; the type it covers takes black, which reads on yellow, and type it
// has not reached yet keeps the face's colour.
// How long the bundled marks take to move to the said word: their Word by
// Word track on Arrive, as a layer's "motion".
static const double MarkTime = 0.3;
static NSString *const MarkMotion = @"\"motion\": {\"words\": [{\"value\": \"uArrive\", \"keyframes\":"
                                     @" [{\"atMs\": 0, \"value\": 0}, {\"atMs\": 300, \"value\": 1, \"easing\": \"ease-out\"}]}]}";

// A look of one marking layer, moving as the bundled marks do, given the
// layer's other fields.
static NSString *MarkLook(NSString *layer) {
  return [NSString stringWithFormat:@"{\"layers\": [{%@, %@}]}", layer, MarkMotion];
}

static void testPillsSlideToTheSaidWord(void) {
  NSString *pill = MarkLook(@"\"shader\": \"pill\", \"values\": {\"uPadding\": 0.1}");
  TextScene *scene = SpeechScene(@"one two three", pill, (TextTiming){1.5, 3, Both, 0});
  NSArray<TextWord *> *words = scene.layout.words;
  CGRect box = InkRect(scene), word = words[1].bounds;
  assert(Near(CGRectGetMinX(box), CGRectGetMinX(word) - 10.8, 2) && Near(CGRectGetMaxX(box), CGRectGetMaxX(word) + 10.8, 2));
  TextScene *sliding = SpeechScene(@"one two three", pill, (TextTiming){1 + MarkTime / 2, 3, Both, 0});
  CGRect moving = InkRect(sliding);
  assert(CGRectGetMinX(moving) > CGRectGetMinX(words[0].bounds) && CGRectGetMinX(moving) < CGRectGetMinX(box) - 5);
  NSString *onPill = [NSString stringWithFormat:@"{\"layers\": [{\"shader\": \"face\"}, {\"shader\": \"pill\", %@}]}", MarkMotion];
  TextScene *both = SpeechScene(@"one two three", onPill, (TextTiming){1.5, 3, Both, 0});
  TextScene *plain = SpeechScene(@"one two three", @"{}", TextTimingStill);
  simd_float4 said = SolidColour(both, plain, word), other = SolidColour(both, plain, words[2].bounds);
  assert(Near(said.x, 0, 0.01) && Near(said.w, 1, 0.01) && Near(other.x, 1, 0.01));
  TextTiming halfway = {1 + MarkTime / 2, 3, Both, 0};
  CGFloat reach = CGRectGetMaxX(InkRect(SpeechScene(@"one two three", pill, halfway))) + 3;
  assert(reach < CGRectGetMaxX(word) - 6);
  CGRect ahead = CGRectMake(reach, CGRectGetMinY(word), CGRectGetMaxX(word) - reach, CGRectGetHeight(word));
  assert(Near(SolidColour(SpeechScene(@"one two three", onPill, halfway), plain, ahead).x, 1, 0.01));
}

// An underline runs under the said word at its distance below the baseline,
// as wide as the word, and stays solid under a word that comes on as it is
// said while the word fades in.
static void testUnderlinesSitUnderTheSaidWord(void) {
  NSString *look = @"{\"layers\": [{\"shader\": \"underline\", \"values\": {\"uThickness\": 0.08, \"uBelow\": 0.17}}]}";
  TextScene *scene = SpeechScene(@"one two three", look, (TextTiming){2.5, 3, Both, 0});
  CGRect line = InkRect(scene), word = scene.layout.words[2].bounds;
  assert(Near(CGRectGetMidY(line), scene.layout.lines[0].baseline.y - 0.17 * 108, 1.5));
  assert(Near(CGRectGetHeight(line), 0.08 * 108, 2));
  assert(Near(CGRectGetMinX(line), CGRectGetMinX(word), 1.5) && Near(CGRectGetMaxX(line), CGRectGetMaxX(word), 1.5));
  NSString *revealed = @"{\"layers\": [{\"shader\": \"underline\"}], \"words\": {\"reveal\": true}, \"motion\": {\"in\": {\"word\":"
                       @" [{\"property\": \"opacity\", \"keyframes\": [{\"atMs\": 0, \"value\": 0}, {\"atMs\": 200, \"value\": 1}]}]}}}";
  TextScene *arriving = SpeechScene(@"one two three", revealed, (TextTiming){1.05, 3, Both, 0});
  CGRect second = arriving.layout.words[1].bounds;
  float *pixels = Render(arriving, Frame, Frame);
  simd_float4 under = PixelAt(pixels, (int)CGRectGetMidX(second), (int)(arriving.layout.lines[0].baseline.y - 0.17 * 108));
  free(pixels);
  assert(under.w > 0.99);
}

// A said colour paints the said word in it, the rest in the face's.
static void testSaidWordsTakeTheirColour(void) {
  TextScene *scene = SpeechScene(@"one two three", @"{\"words\": {\"color\": \"#00ff00\"}}", (TextTiming){0.2, 3, Both, 0});
  TextScene *plain = SpeechScene(@"one two three", @"{}", TextTimingStill);
  simd_float4 said = SolidColour(scene, plain, scene.layout.words[0].bounds);
  simd_float4 other = SolidColour(scene, plain, scene.layout.words[1].bounds);
  assert(Near(said.x, 0, 0.01) && Near(said.y, 1, 0.01) && Near(other.x, 1, 0.01));
}

// A word's glow comes up as it is said while the glow on the word before
// dies away, leaving the said word alone.
static void testWordGlowsHandOver(void) {
  NSString *look = MarkLook(@"\"shader\": \"wordGlow\", \"values\": {\"uRadius\": 0.2}");
  TextScene *fading = SpeechScene(@"one two three", look, (TextTiming){1 + MarkTime / 2, 3, Both, 0});
  NSArray<TextWord *> *words = fading.layout.words;
  CGRect both = InkRect(fading);
  assert(CGRectGetMinX(both) < CGRectGetMinX(words[0].bounds) && CGRectGetMaxX(both) > CGRectGetMaxX(words[1].bounds));
  CGRect alone = InkRect(SpeechScene(@"one two three", look, (TextTiming){1.5, 3, Both, 0}));
  assert(CGRectGetMinX(alone) > CGRectGetMaxX(words[0].bounds) && CGRectGetMaxX(alone) < CGRectGetMinX(words[2].bounds));
}

// Revealed words come on as they are said, punctuation with its word, and
// with a few showing each goes off as the word that many after it is said. A
// still preview shows every word.
static void testRevealedWordsComeAndGo(void) {
  NSString *reveal = @"{\"words\": {\"reveal\": true}}";
  TextScene *first = SpeechScene(@"(one) two three", reveal, (TextTiming){0.5, 3, Both, 0});
  NSArray<TextWord *> *words = first.layout.words;
  CGRect shown = InkRect(first);
  assert(NSEqualRanges(words[0].range, NSMakeRange(0, 5)) && NSEqualRanges(words[1].range, NSMakeRange(6, 3)));
  // The box runs to the bracket's advance, a little past its ink.
  assert(CGRectGetMaxX(shown) <= CGRectGetMaxX(words[0].bounds) + 1 && CGRectGetMaxX(shown) > CGRectGetMaxX(words[0].bounds) - 12);
  NSString *latest = @"{\"words\": {\"reveal\": true, \"visible\": 1}}";
  CGRect last = InkRect(SpeechScene(@"(one) two three", latest, (TextTiming){2.5, 3, Both, 0}));
  assert(CGRectGetMinX(last) >= CGRectGetMinX(words[2].bounds) - 1);
  CGRect still = InkRect(SpeechScene(@"(one) two three", latest, TextTimingStill));
  assert(CGRectGetMinX(still) < CGRectGetMaxX(words[0].bounds) && CGRectGetMaxX(still) > CGRectGetMinX(words[2].bounds));
  // Turning Animate In off shows every word from the start.
  CGRect allOn = InkRect(SpeechScene(@"(one) two three", reveal, (TextTiming){0.5, 3, (TextMotionPlay){NO, YES}, 0}));
  assert(CGRectGetMaxX(allOn) > CGRectGetMinX(words[2].bounds));
}

// With Word by Word off a look's word entrance plays on every word at once,
// and on, a whole-text entrance moves each word as it is said instead, never
// the text and its words both.
static void testWordByWordPlaysTheEntranceOnce(void) {
  NSString *fading = @"{\"motion\": {\"in\": {\"word\": [{\"property\": \"opacity\", \"keyframes\":"
                     @" [{\"atMs\": 0, \"value\": 0}, {\"atMs\": 400, \"value\": 1}]}]}}}";
  TextScene *together = SpeechScene(@"one two three", fading, (TextTiming){0.2, 3, Both, 0});
  CGRect partway = InkRect(together);
  NSArray<TextWord *> *words = together.layout.words;
  assert(CGRectGetMinX(partway) < CGRectGetMaxX(words[0].bounds) && CGRectGetMaxX(partway) > CGRectGetMinX(words[2].bounds));
  // Held a quarter em low for ten seconds, so every word has settled there.
  NSString *held = @"\"motion\": {\"in\": {\"whole\": [{\"property\": \"offsetY\", \"keyframes\":"
                   @" [{\"atMs\": 0, \"value\": 0.25}, {\"atMs\": 10000, \"value\": 0.25}]}]}}";
  CGRect still = InkRect(SpeechScene(@"one two three", @"{}", TextTimingStill));
  CGRect whole = InkRect(SpeechScene(@"one two three", [NSString stringWithFormat:@"{%@}", held], (TextTiming){2.9, 3, Both, 0}));
  CGRect each = InkRect(SpeechScene(@"one two three", [NSString stringWithFormat:@"{\"words\": {\"reveal\": true}, %@}", held],
                                    (TextTiming){2.9, 3, Both, 0}));
  double wholeDrop = CGRectGetMinY(still) - CGRectGetMinY(whole), eachDrop = CGRectGetMinY(still) - CGRectGetMinY(each);
  assert(wholeDrop > 5 && Near(eachDrop, wholeDrop, 2));
}

// With Word by Word on, a look's Word by Word phase moves each word as it is
// said in place of the in phase, which then plays on nothing, and a word
// stays hidden until it is said whatever the phase moves.
static void testWordByWordPhaseReplacesTheEntrance(void) {
  NSString *held = @"\"motion\": {\"in\": {\"whole\": [{\"property\": \"offsetY\", \"keyframes\":"
                   @" [{\"atMs\": 0, \"value\": 0.25}, {\"atMs\": 10000, \"value\": 0.25}]}]},"
                   @" \"words\": {\"word\": [{\"property\": \"offsetX\", \"keyframes\":"
                   @" [{\"atMs\": 0, \"value\": 0.25}, {\"atMs\": 10000, \"value\": 0.25}]}]}}";
  TextScene *plain = SpeechScene(@"one two three", @"{}", TextTimingStill);
  CGRect still = InkRect(plain);
  NSString *look = [NSString stringWithFormat:@"{\"words\": {\"reveal\": true}, %@}", held];
  CGRect each = InkRect(SpeechScene(@"one two three", look, (TextTiming){2.9, 3, Both, 0}));
  assert(Near(CGRectGetMinY(each), CGRectGetMinY(still), 1) && CGRectGetMinX(each) - CGRectGetMinX(still) > 5);
  CGRect whole = InkRect(SpeechScene(@"one two three", [NSString stringWithFormat:@"{%@}", held], (TextTiming){2.9, 3, Both, 0}));
  assert(CGRectGetMinY(still) - CGRectGetMinY(whole) > 5 && Near(CGRectGetMinX(whole), CGRectGetMinX(still), 1));
  CGRect first = InkRect(SpeechScene(@"one two three", look, (TextTiming){0.5, 3, Both, 0}));
  assert(CGRectGetMaxX(first) < CGRectGetMinX(plain.layout.words[1].bounds));
}

// A word's animation finishes by the time the next word is said: with words
// a second apart and a two-second entrance, the first two play it twice as
// fast, halfway through it half a second after they are said, while the
// last, with no word after it, fits and plays it at its own pace.
static void testWordsFitTheirAnimationBeforeTheNext(void) {
  NSString *look = @"{\"words\": {\"reveal\": true}, \"motion\": {\"words\": {\"word\": [{\"property\": \"offsetY\","
                   @" \"keyframes\": [{\"atMs\": 0, \"value\": 1}, {\"atMs\": 2000, \"value\": 0}]}]}}}";
  CGFloat (^drop)(NSUInteger, double) = ^CGFloat(NSUInteger word, double elapsed) {
    TextScene *scene = SpeechScene(@"one two three", look, (TextTiming){elapsed, 3, Both, 0});
    return -[scene transformOfWord:word].ty / 108;
  };
  assert(Near(drop(0, 0.5), 0.5, 1e-3) && Near(drop(1, 1.5), 0.5, 1e-3) && Near(drop(0, 1.01), 0, 1e-3));
  assert(Near(drop(2, 2.5), 0.75, 1e-3));
}

// With Said Word keyframed word by word, a word knows when the next will be
// said as soon as it is said itself, so it plays at the pace that fits from
// its first frame: 'world', said a third of a second before 'hello', is
// already well into its 1.2-second entrance a few frames in.
static void testKeyframedWordsKnowTheirPace(void) {
  double (^count)(double) = ^double(double t) {
    return t < 1.95 ? 1 : t < 2.2833 ? 2 : 3;
  };
  NSString *look = @"{\"words\": {\"reveal\": true}, \"motion\": {\"words\": {\"word\": [{\"property\": \"offsetY\","
                   @" \"keyframes\": [{\"atMs\": 0, \"value\": 1}, {\"atMs\": 1200, \"value\": 0}]}]}}}";
  CGFloat (^drop)(double) = ^CGFloat(double elapsed) {
    TextState *state = [[TextState alloc] initWithText:@"text world hello"
                                                 style:MakeStyle(@"Helvetica Neue", 108)
                                             placement:At(Centre)
                                                  look:[TextLook lookWithJSONString:look]
                                                timing:(TextTiming){elapsed, 5, Both, 0}
                                             wordTimes:TextWordTimesCounted(count, 5, elapsed, 3, 0)];
    return -[[TextScene sceneWithState:state frame:Frame.size] transformOfWord:1].ty / 108;
  };
  double pace = 1.2 / (2.2833 - 1.95);
  assert(Near(drop(2.0), 1 - 0.05 * pace / 1.2, 0.01) && Near(drop(2.2), 1 - 0.25 * pace / 1.2, 0.01));
  assert(Near(drop(2.3), 0, 1e-3));
  // 'hello', the last word, fits and plays at its own pace again.
  CGFloat (^last)(double) = ^CGFloat(double elapsed) {
    TextState *state = [[TextState alloc] initWithText:@"text world hello"
                                                 style:MakeStyle(@"Helvetica Neue", 108)
                                             placement:At(Centre)
                                                  look:[TextLook lookWithJSONString:look]
                                                timing:(TextTiming){elapsed, 5, Both, 0}
                                             wordTimes:TextWordTimesCounted(count, 5, elapsed, 3, 0)];
    return -[[TextScene sceneWithState:state frame:Frame.size] transformOfWord:2].ty / 108;
  };
  assert(Near(last(2.3333), 1 - 0.05 / 1.2, 0.01));
}

// A word fading in under the pill fades in already turned dark, never showing
// its own white first, over a pill that stays solid, as it does on a word
// that comes on as it is said; and the pill sliding to the next word blurs
// itself: its edges soften without the frame being drawn at samples.
static void testPillTurnsTheWordAsItFadesIn(void) {
  NSString *look = @"{\"layers\": [{\"shader\": \"face\"}, {\"shader\": \"pill\", \"values\": {\"uColor\": \"#ffd60a\"}}],"
                   @" \"motion\": {\"in\": {\"word\": [{\"property\": \"opacity\", \"keyframes\":"
                   @" [{\"atMs\": 0, \"value\": 0}, {\"atMs\": 200, \"value\": 1}]}]}}}";
  TextScene *fading = SpeechScene(@"one two three", look, (TextTiming){0.1, 3, Both, 0});
  TextScene *plain = SpeechScene(@"one two three", @"{}", TextTimingStill);
  simd_float4 inked = SolidColour(fading, plain, fading.layout.words[0].bounds);
  // Dark type half faded in over the solid yellow pill; the white face
  // showing through would bring in blue, which the pill has almost none of.
  assert(inked.w > 0.99 && inked.z / inked.w < 0.05);
  NSString *revealed = [look stringByReplacingOccurrencesOfString:@"\"motion\"" withString:@"\"words\": {\"reveal\": true}, \"motion\""];
  TextScene *arriving = SpeechScene(@"one two three", revealed, (TextTiming){1.05, 3, Both, 0});
  assert(SolidColour(arriving, plain, arriving.layout.words[1].bounds).w > 0.99);
  // The second word is said at a second, and the pill slides to it.
  const double frame = 1.0 / 30;
  NSString *pill = MarkLook(@"\"shader\": \"pill\"");
  TextScene *sliding = SpeechScene(@"one two three", pill, (TextTiming){1.05, 3, Both, frame});
  TextScene *before = SpeechScene(@"one two three", pill, (TextTiming){1.05 - frame, 3, Both, 0});
  assert(TextExposureSamples(before, sliding, 1) == 0);
  size_t (^softPixels)(TextScene *) = ^size_t(TextScene *scene) {
    float *pixels = Render(scene, Frame, Frame);
    int row = (int)CGRectGetMidY(scene.layout.words[1].bounds);
    size_t soft = 0;
    for (int x = 0; x < 1920; ++x) {
      float alpha = PixelAt(pixels, x, row).w;
      soft += alpha > 0.02f && alpha < 0.98f;
    }
    free(pixels);
    return soft;
  };
  size_t sharp = softPixels(SpeechScene(@"one two three", pill, (TextTiming){1.05, 3, Both, 0}));
  assert(softPixels(sliding) > sharp + 10);
}

// To a word on another line the pill crosses over: it fades out on the word
// before while it fades in on the said word, as its Word by Word track
// arrives, rather than jumping between frames.
static void testPillsCrossOverToAnotherLine(void) {
  NSString *pill = MarkLook(@"\"shader\": \"pill\"");
  TextScene *(^at)(double) = ^TextScene *(double elapsed) {
    return SpeechScene(@"one two\nthree", pill, (TextTiming){elapsed, 3, Both, 0});
  };
  TextScene *halfway = at(2 + MarkTime / 2);
  NSArray<TextWord *> *words = halfway.layout.words;
  TextSaidGeometry geometry = halfway.saidGeometry;
  assert(halfway.said.word == 2 && geometry.path == TextSaidPathCrosses && CGRectEqualToRect(geometry.from, words[1].bounds));
  // Just after the word is said the pill is still where it settled on the
  // word before, halfway it shows on both lines, and once crossed it sits on
  // the said word alone.
  CGRect before = InkRect(at(1.9)), after = InkRect(at(2 + MarkTime + 0.05)), ink = InkRect(halfway);
  assert(CGRectGetMinY(before) > CGRectGetMinY(after) + 20);
  assert(CGRectEqualToRect(InkRect(at(2.0001)), before));
  assert(Near(CGRectGetMaxY(ink), CGRectGetMaxY(before), 1) && Near(CGRectGetMinY(ink), CGRectGetMinY(after), 1));
}

// A mark moves as its layer's Word by Word track says: a pill whose track
// runs twice as long is still on its way when the bundled one has arrived,
// and one with no track is there as soon as the word is said.
static void testMarksMoveByTheirTrack(void) {
  CGRect (^pillAt)(double, double) = ^CGRect(double ms, double elapsed) {
    NSString *motion = [MarkMotion stringByReplacingOccurrencesOfString:@"300" withString:[NSString stringWithFormat:@"%g", ms]];
    NSString *look = ms ? [NSString stringWithFormat:@"{\"layers\": [{\"shader\": \"pill\", %@}]}", motion]
                        : @"{\"layers\": [{\"shader\": \"pill\"}]}";
    return InkRect(SpeechScene(@"one two three", look, (TextTiming){elapsed, 3, Both, 0}));
  };
  CGRect arrived = pillAt(MarkTime * 1000, 1 + MarkTime);
  assert(CGRectGetMinX(pillAt(2 * MarkTime * 1000, 1 + MarkTime)) < CGRectGetMinX(arrived) - 5);
  assert(Near(CGRectGetMinX(pillAt(0, 1.001)), CGRectGetMinX(arrived), 1));
}

// An underline draws out from its left as its in track says, reaches the
// said word's width once drawn, and as its out track takes it away, goes on
// the way it was drawn: its left end follows its right.
static void testUnderlinesDrawOn(void) {
  NSString *look = @"{\"layers\": [{\"shader\": \"underline\", \"motion\": {\"in\": [{\"value\": \"uDraw\", \"keyframes\":"
                   @" [{\"atMs\": 0, \"value\": 0}, {\"atMs\": 400, \"value\": 1}]}]}}]}";
  TextScene *drawing = SpeechScene(@"one two three", look, (TextTiming){0.2, 3, Both, 0});
  CGRect word = drawing.layout.words[0].bounds, half = InkRect(drawing);
  CGRect whole = InkRect(SpeechScene(@"one two three", look, (TextTiming){0.9, 3, Both, 0}));
  assert(Near(CGRectGetMinX(half), CGRectGetMinX(word), 1.5) && Near(CGRectGetWidth(half), CGRectGetWidth(word) / 2, 3));
  assert(Near(CGRectGetWidth(whole), CGRectGetWidth(word), 3));
  NSString *leaving = @"{\"layers\": [{\"shader\": \"underline\", \"motion\": {\"out\": [{\"value\": \"uDraw\", \"keyframes\":"
                      @" [{\"atMs\": 0, \"value\": 1}, {\"atMs\": 400, \"value\": 0}]}]}}]}";
  TextScene *going = SpeechScene(@"one two three", leaving, (TextTiming){2.8, 3, Both, 0});
  CGRect last = going.layout.words[2].bounds, rest = InkRect(going);
  assert(Near(CGRectGetMaxX(rest), CGRectGetMaxX(last), 1.5) && Near(CGRectGetWidth(rest), CGRectGetWidth(last) / 2, 3));
}

// Underline's line and Highlight's pill finish going off a few frames
// before the text has faded, so they never vanish mid-move: near the end the
// text still shows but nothing of either mark does.
static void testMarksFinishBeforeTheFade(void) {
  TextTemplateLibrary *library = [[TextTemplateLibrary alloc] initWithBundledDirectory:[NSURL fileURLWithPath:@(getenv("KF_TEMPLATES"))]
                                                                         userDirectory:nil];
  for (NSString *identifier in @[ @"underline", @"highlight" ]) {
    TextTemplate *template = nil;
    for (TextTemplate *each in library.templates)
      if ([each.identifier isEqualToString:identifier]) template = each;
    TextState *still = TextPreviewState(template, @"one two", 108);
    TextScene *scene = [TextScene sceneWithState:TextPreviewAtTiming(still, (TextTiming){2.96, 3, Both, 0}) frame:Frame.size];
    CGRect ink = InkRect(scene), words = CGRectUnion(scene.layout.words[0].bounds, scene.layout.words[1].bounds);
    // The outline reaches a few pixels past the words; the line sits a fifth
    // of an em below them and the pill an eighth of one past their end.
    assert(!CGRectIsNull(ink) && CGRectGetMinY(ink) > CGRectGetMinY(words) - 10 && CGRectGetMaxX(ink) < CGRectGetMaxX(words) + 9);
    TextScene *going = [TextScene sceneWithState:TextPreviewAtTiming(still, (TextTiming){2.75, 3, Both, 0}) frame:Frame.size];
    CGRect marked = InkRect(going);
    assert(CGRectGetMinY(marked) < CGRectGetMinY(words) - 10 || CGRectGetMaxX(marked) > CGRectGetMaxX(words) + 9);
  }
}

// A said colour moves over with its Word by Word track: halfway the said word
// and the word before share it, and once there the said word has it alone.
static void testSaidColoursFadeAcross(void) {
  NSString *look = @"{\"words\": {\"color\": \"#00ff00\"}, \"layers\": [{\"shader\": \"face\", \"motion\": {\"words\":"
                   @" [{\"value\": \"uArrive\", \"keyframes\": [{\"atMs\": 0, \"value\": 0}, {\"atMs\": 200, \"value\": 1}]}]}}]}";
  TextScene *plain = SpeechScene(@"one two three", @"{}", TextTimingStill);
  TextScene *halfway = SpeechScene(@"one two three", look, (TextTiming){1.1, 3, Both, 0});
  NSArray<TextWord *> *words = halfway.layout.words;
  simd_float4 said = SolidColour(halfway, plain, words[1].bounds), before = SolidColour(halfway, plain, words[0].bounds);
  assert(Near(said.x, 0.5, 0.05) && Near(said.y, 1, 0.01) && Near(before.x, 0.5, 0.05));
  TextScene *there = SpeechScene(@"one two three", look, (TextTiming){1.5, 3, Both, 0});
  assert(Near(SolidColour(there, plain, words[1].bounds).x, 0, 0.01) && Near(SolidColour(there, plain, words[0].bounds).x, 1, 0.01));
}

// The words settings and the marking layers keep what they set through JSON,
// a control with no value taking its shader's default.
static void testWordsRoundTrip(void) {
  NSString *json = @"{\"words\": {\"reveal\": true, \"visible\": 3, \"color\": \"#4ade80\"}, \"layers\": ["
                    "{\"shader\": \"pill\", \"values\": {\"uPadding\": 0.3}}, {\"shader\": \"underline\"},"
                    " {\"shader\": \"face\"}]}";
  TextLook *look = [TextLook lookWithJSONString:[TextLook lookWithJSONString:json].JSONString];
  assert(look.words.reveal && look.words.visible == 3 && look.words.coloured && look.followsSpeech);
  assert([look.layers[0].shader isEqualToString:@"pill"] && Near([look.layers[0] valueNamed:@"uPadding" fallback:0].x, 0.3, 1e-6));
  assert([look.layers[1] valueNamed:@"uBelow" fallback:0].x == 0.17f && [look.layers[2].shader isEqualToString:@"face"]);
  assert(![TextLook lookWithJSONString:@"{}"].followsSpeech && ![TextLook plain].JSONObject[@"words"]);
  assert([TextLook lookWithJSONString:@"{\"words\": {\"visible\": 99}}"].words.visible == TextWordsVisibleLimit);
}

// Word timings say the word their last mark names, from the start of a run
// of marks naming it, nothing before the first mark, at a 0 or past the
// text's words; each word starts at its first mark, never when none names it.
static void testWordTimesSayTheMarkedWord(void) {
  TextWordTimes *times = [TextWordTimes timesWithSeconds:@[ @2.5, @0.2, @0.9, @1.4, @2.0 ] words:@[ @9, @1, @3, @3, @0 ]];
  assert([times.seconds.firstObject doubleValue] == 0.2 && [times.words.lastObject integerValue] == 9);
  assert([times saidAt:0.1 count:3].word == NSNotFound);
  TextSaid first = [times saidAt:0.5 count:3], third = [times saidAt:1.6 count:3];
  assert(first.word == 0 && Near(first.since, 0.3, 1e-9) && third.word == 2 && Near(third.since, 0.7, 1e-9));
  assert([times saidAt:2.2 count:3].word == NSNotFound && [times saidAt:2.6 count:3].word == NSNotFound);
  assert([times startOfWord:2] == 0.9 && isinf([times startOfWord:1]));
  assert(![TextWordTimes timesWithSeconds:@[] words:@[]]);
}

// Timed words move the marks and bring words on when their marks say, not at
// the even pace, and the timings reach the render with the rest of the state.
static void testTimedWordsDriveTheMarks(void) {
  TextWordTimes *times = [TextWordTimes timesWithSeconds:@[ @0.1, @0.8 ] words:@[ @1, @3 ]];
  NSString *pill = @"{\"layers\": [{\"shader\": \"pill\", \"values\": {\"uPadding\": 0.1}}], \"words\": {\"reveal\": true}}";
  TextState *state = [[TextState alloc] initWithText:@"one two three"
                                               style:MakeStyle(@"Helvetica Neue", 108)
                                           placement:At(Centre)
                                                look:[TextLook lookWithJSONString:pill]
                                              timing:(TextTiming){1.2, 3, Both, 0}
                                           wordTimes:times];
  TextScene *scene = [TextScene sceneWithState:state frame:Frame.size];
  assert(scene.said.word == 2);
  CGRect box = InkRect(scene), third = scene.layout.words[2].bounds;
  assert(Near(CGRectGetMinX(box), CGRectGetMinX(third) - 10.8, 2));
  // The second word is never said, so it never comes on.
  NSString *reveal = @"{\"words\": {\"reveal\": true}}";
  TextState *revealed = [[TextState alloc] initWithText:@"one two three"
                                                  style:MakeStyle(@"Helvetica Neue", 108)
                                              placement:At(Centre)
                                                   look:[TextLook lookWithJSONString:reveal]
                                                 timing:(TextTiming){1.2, 3, Both, 0}
                                              wordTimes:times];
  TextScene *shown = [TextScene sceneWithState:revealed frame:Frame.size];
  uint8_t *coverage = Paint(shown, Frame, Frame);
  NSArray<TextWord *> *words = shown.layout.words;
  BOOL second = NO, last = NO;
  for (int x = (int)CGRectGetMinX(words[1].bounds); x < (int)CGRectGetMaxX(words[1].bounds); ++x)
    second |= coverage[(int)CGRectGetMidY(words[1].bounds) * 1920 + x] > 0;
  for (int x = (int)CGRectGetMinX(words[2].bounds); x < (int)CGRectGetMaxX(words[2].bounds); ++x)
    last |= coverage[(int)CGRectGetMidY(words[2].bounds) * 1920 + x] > 0;
  free(coverage);
  assert(!second && last);
  TextState *carried = [TextState stateWithData:state.data];
  assert([carried.wordTimes.seconds isEqualToArray:times.seconds] && [carried.wordTimes.words isEqualToArray:times.words]);
  assert(![TextState stateWithData:[[TextState alloc] initWithText:@"x" style:MakeStyle(@"Helvetica Neue", 10) placement:At(Centre) look:[TextLook plain] timing:TextTimingStill].data].wordTimes);
}

// Read from a count rising linearly between keyframes, the times land where
// each word's keyframe is, only recent words need searching besides the next,
// whose start is found ahead, nothing is said before the first word or once
// the count passes the last, and a count that never rises gives no timings.
static void testCountedWordsFindTheirKeyframes(void) {
  // Keyframes: 0 at 0s, 1 at 0.4s, 2 at 0.75s, 3 at 1.6s, 4 (one past) at 2.4s.
  double (^count)(double) = ^double(double t) {
    const double at[] = {0, 0.4, 0.75, 1.6, 2.4}, value[] = {0, 1, 2, 3, 4};
    if (t <= 0) return 0;
    for (int i = 0; i < 4; ++i)
      if (t < at[i + 1]) return value[i] + (value[i + 1] - value[i]) * (t - at[i]) / (at[i + 1] - at[i]);
    return 4;
  };
  TextWordTimes *before = TextWordTimesCounted(count, 3, 0.2, 3, 0);
  assert(before && [before saidAt:0.2 count:3].word == NSNotFound && isinf([before startOfWord:1]));
  assert(Near([before startOfWord:0], 0.4, 1e-3));
  // The next word's start is known before it is said, but it is not said yet.
  TextWordTimes *second = TextWordTimesCounted(count, 3, 1.0, 3, 0);
  assert([second saidAt:1.0 count:3].word == 1 && Near([second startOfWord:2], 1.6, 1e-3));
  TextWordTimes *third = TextWordTimesCounted(count, 3, 1.9, 3, 0);
  TextSaid said = [third saidAt:1.9 count:3];
  assert(said.word == 2 && Near(said.since, 0.3, 1e-3) && Near([third startOfWord:1], 0.75, 1e-3));
  assert([third startOfWord:0] < -1000);
  TextWordTimes *window = TextWordTimesCounted(count, 3, 1.9, 3, 3);
  assert(Near([window startOfWord:0], 0.4, 1e-3));
  TextWordTimes *after = TextWordTimesCounted(count, 3, 2.6, 3, 0);
  assert([after saidAt:2.6 count:3].word == NSNotFound && [after startOfWord:2] < 2);
  assert(!TextWordTimesCounted(^double(double __unused t) { return 0; }, 3, 1, 3, 0));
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
    testWordByWordPlaysTheEntranceOnce();
    testWordByWordPhaseReplacesTheEntrance();
    testWordsFitTheirAnimationBeforeTheNext();
    testKeyframedWordsKnowTheirPace();
    testPillTurnsTheWordAsItFadesIn();
    testPillsCrossOverToAnotherLine();
    testMarksMoveByTheirTrack();
    testUnderlinesDrawOn();
    testSaidColoursFadeAcross();
    testMarksFinishBeforeTheFade();
    testWordsRoundTrip();
    testWordTimesSayTheMarkedWord();
    testTimedWordsDriveTheMarks();
    testCountedWordsFindTheirKeyframes();
    puts("SpeechTests passed");
  }
  return 0;
}
