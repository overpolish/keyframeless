/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// How a look's motion poses the text over a clip: easings, tracks held
// before and after their keyframes, words following one another, the out
// phase finishing with the clip on its last shown frame, and phases a clip
// turns off.
#import "TestSupport.h"
#import "TextLookJSON.h"
#import "TextMotionPresets.h"
#import "TextState.h"

static TextMotion *Motion(NSDictionary *json) {
  return [TextMotion motionWithJSONObject:json];
}

static NSDictionary *Fade(double from, double to, double ms) {
  return @{@"property" : @"opacity", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @(from)}, @{@"atMs" : @(ms), @"value" : @(to)} ]};
}

static const TextMotionPlay Both = {YES, YES};

// Easings start at 0 and end at 1; ease-out runs ahead of linear and ease-in
// behind; back-out passes its end before settling.
static void testEasings(void) {
  for (TextEasing easing = TextEasingLinear; easing <= TextEasingBackOut; ++easing) {
    assert(Near(TextEased(easing, 2, 0), 0, 1e-9) && Near(TextEased(easing, 2, 1), 1, 1e-9));
  }
  assert(TextEased(TextEasingOut, 0, 0.5) > 0.5 && TextEased(TextEasingIn, 0, 0.5) < 0.5);
  assert(TextEased(TextEasingBackOut, 2.5, 0.8) > 1);
}

// A track holds its first value before it starts and its last after it
// ends, and eases between keyframes in time order whatever order they came in.
static void testTracksHoldTheirEnds(void) {
  TextMotion *motion = Motion(@{
    @"in" : @{@"whole" : @[ @{
      @"property" : @"offsetY",
      @"keyframes" : @[ @{@"atMs" : @200, @"value" : @0}, @{@"atMs" : @0, @"value" : @0.4} ]
    } ]}
  });
  TextMotionTrack *track = motion.in.whole.firstObject;
  assert(track.property == TextMotionOffsetY && Near(track.duration, 0.2, 1e-9));
  assert(Near([track valueAtTime:-1], 0.4, 1e-9) && Near([track valueAtTime:5], 0, 1e-9));
  assert(Near([track valueAtTime:0.1], 0.2, 1e-9));
}

// The in phase runs from the clip's start on every word at once, and leaves
// everything at rest once done; a word coming on as it is said plays the
// word tracks, or the whole text's where there are none.
static void testWordsComeOnTogether(void) {
  TextMotion *motion = Motion(@{@"in" : @{@"word" : @[ Fade(0, 1, 100) ]}});
  assert(Near([motion wordPoseAt:0.05 duration:4 play:Both].opacity, 0.5, 1e-9));
  assert(TextPoseIsRest([motion wordPoseAt:0.3 duration:4 play:Both]));
  assert(TextPoseIsRest([motion wholePoseAt:0 duration:4 play:Both]));
  assert(Near(motion.in.duration, 0.1, 1e-9));
  TextMotion *whole = Motion(@{@"in" : @{@"whole" : @[ Fade(0, 1, 200) ]}});
  assert(Near([whole wordInPoseAt:0.1].opacity, 0.5, 1e-9) && TextPoseIsRest([whole wordInPoseAt:1]));
  assert([[TextMotion still] wordInPoseAt:-0.1].opacity == 0 && TextPoseIsRest([[TextMotion still] wordInPoseAt:0]));
}

// The Word by Word phase is a phase of word and character tracks in JSON,
// with none for the whole text, comes back as it went, and keeps a word
// hidden until it is said whatever its tracks move.
static void testWordByWordPhaseRoundTrips(void) {
  NSDictionary *nudge = @{@"property" : @"offsetX", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0.5}, @{@"atMs" : @200, @"value" : @0} ]};
  TextMotion *motion = Motion(@{@"words" : @{@"whole" : @[ nudge ], @"word" : @[ nudge ]}});
  assert(motion.words.word.count == 1 && !motion.words.whole.count && motion.in.isEmpty);
  assert([Motion(motion.JSONObject).JSONObject isEqual:motion.JSONObject] && [motion.JSONObject[@"words"][@"word"] count] == 1);
  assert(!motion.JSONObject[@"words"][@"whole"]);
  assert(!Motion(@{}).JSONObject[@"words"]);
  assert([motion wordByWordPoseAt:-0.1].opacity == 0 && Near([motion wordByWordPoseAt:0.1].offsetX, 0.25, 1e-9));
  assert(TextPoseIsRest([motion wordByWordPoseAt:1]));
}

// Characters take the cycle's sets in turn, starting again after the last, so
// 'WORD' comes in from four sides and a fifth character from the first side
// again; each starts at its place in the order across the spread, which the
// phase's duration includes; the whole survives JSON, and a phase that moves
// no characters writes none.
static void testCharactersCycleAndSpread(void) {
  NSArray *(^from)(NSString *, double) = ^NSArray *(NSString *property, double value) {
    return @[ @{@"property" : property, @"keyframes" : @[ @{@"atMs" : @0, @"value" : @(value)}, @{@"atMs" : @200, @"value" : @0} ]} ];
  };
  NSDictionary *radial = @{
    @"cycle" : @[ from(@"offsetX", -1), from(@"offsetY", -1), from(@"offsetX", 1), from(@"offsetY", 1) ],
    @"spreadMs" : @300,
    @"order" : @"forward"
  };
  TextMotion *motion = Motion(@{@"in" : @{@"character" : radial}});
  TextCharacterTracks *characters = motion.in.character;
  assert(characters.cycle.count == 4 && Near(characters.spread, 0.3, 1e-9) && Near(motion.in.duration, 0.5, 1e-9));
  assert(motion.hasCharacterMotion && !Motion(@{}).hasCharacterMotion);
  TextPose w = [motion characterPoseOf:0 count:5 at:0 duration:4 play:Both], o = [motion characterPoseOf:1 count:5 at:0.075 duration:4 play:Both];
  TextPose r = [motion characterPoseOf:2 count:5 at:0.15 duration:4 play:Both], d = [motion characterPoseOf:3 count:5 at:0.225 duration:4 play:Both];
  TextPose fifth = [motion characterPoseOf:4 count:5 at:0.3 duration:4 play:Both];
  assert(Near(w.offsetX, -1, 1e-6) && Near(o.offsetY, -1, 1e-6) && Near(r.offsetX, 1, 1e-6) && Near(d.offsetY, 1, 1e-6));
  assert(Near(fifth.offsetX, -1, 1e-6) && fifth.offsetY == 0 && o.offsetX == 0);
  assert(TextPoseIsRest([motion characterPoseOf:4 count:5 at:0.5 duration:4 play:Both]));
  assert(Near([characters startOfCharacter:4 count:5], 0.3, 1e-9) && [characters startOfCharacter:0 count:1] == 0);
  TextCharacterTracks *(^ordered)(NSString *) = ^TextCharacterTracks *(NSString *order) {
    NSMutableDictionary *json = [radial mutableCopy];
    json[@"order"] = order;
    return Motion(@{@"in" : @{@"character" : json}}).in.character;
  };
  assert(Near([ordered(@"backward") startOfCharacter:0 count:5], 0.3, 1e-9) && [ordered(@"backward") startOfCharacter:4 count:5] == 0);
  assert([ordered(@"middle") startOfCharacter:2 count:5] == 0 && Near([ordered(@"middle") startOfCharacter:0 count:5], 0.3, 1e-9));
  double random = [ordered(@"random") startOfCharacter:3 count:5];
  assert(random >= 0 && random <= 0.3 && random == [ordered(@"random") startOfCharacter:3 count:5]);
  assert([Motion(motion.JSONObject).JSONObject isEqual:motion.JSONObject] && [motion.JSONObject[@"in"][@"character"][@"order"] isEqual:@"forward"]);
  assert(!Motion(@{@"in" : @{@"word" : from(@"scale", 0)}}).JSONObject[@"in"][@"character"]);
}

// The out phase is timed to finish as the clip does: before it the text is
// at rest, and at the clip's end it has gone, every word together.
static void testOutFinishesWithTheClip(void) {
  TextMotion *motion = Motion(@{@"out" : @{@"whole" : @[ Fade(1, 0, 200) ], @"word" : @[ Fade(1, 0, 100) ]}});
  assert(TextPoseIsRest([motion wholePoseAt:3 duration:4 play:Both]));
  assert(Near([motion wholePoseAt:3.9 duration:4 play:Both].opacity, 0.5, 1e-9));
  assert(Near([motion wholePoseAt:4 duration:4 play:Both].opacity, 0, 1e-9));
  // The words go from 3.9 to 4.
  assert(Near([motion wordPoseAt:3.9 duration:4 play:Both].opacity, 1, 1e-9));
  assert(Near([motion wordPoseAt:3.95 duration:4 play:Both].opacity, 0.5, 1e-9));
}

// A clip's last shown frame is a frame before its out point, so the out
// motion is timed to finish there and that frame shows the text gone.
static void testOutFinishesOnTheLastShownFrame(void) {
  const double frame = 1.0 / 30;
  TextMotion *motion = Motion(@{@"out" : @{@"whole" : @[ Fade(1, 0, 150) ]}});
  TextTiming last = TextTimingInClip(4 - frame, 4, frame, Both);
  assert(Near(last.duration, 4 - frame, 1e-12) && Near(last.elapsed, 4 - frame, 1e-12));
  assert(Near([motion wholePoseAt:last.elapsed duration:last.duration play:Both].opacity, 0, 1e-9));
  TextTiming before = TextTimingInClip(4 - 2 * frame, 4, frame, Both);
  assert([motion wholePoseAt:before.elapsed duration:before.duration play:Both].opacity > 0.1);
  // Without a frame length, or with one as long as the clip, the clip keeps its length.
  assert(TextTimingInClip(1, 4, 0, Both).duration == 4 && TextTimingInClip(0, 0.02, 0.04, Both).duration == 0.02);
  assert(TextTimingInClip(1, 0, frame, Both).duration == 0);
}

// A clip that turns a phase off stands still through it.
static void testPhasesCanBeTurnedOff(void) {
  TextMotion *motion = Motion(@{@"in" : @{@"whole" : @[ Fade(0, 1, 100) ]}, @"out" : @{@"whole" : @[ Fade(1, 0, 100) ]}});
  TextMotionPlay none = {NO, NO};
  assert(TextPoseIsRest([motion wholePoseAt:0 duration:2 play:none]));
  assert(TextPoseIsRest([motion wholePoseAt:2 duration:2 play:none]));
  assert(Near([motion wholePoseAt:0 duration:2 play:(TextMotionPlay){YES, NO}].opacity, 0, 1e-9));
}

// Poses combine as layered motion does: opacity and scale multiply, offsets
// and turns add.
static void testPosesCombine(void) {
  TextPose a = {0.5, 2, 1, 0, 10, 20, 30}, b = {0.5, 0.5, 0.5, 1, 5, 10, -30};
  TextPose both = TextPoseCombined(a, b);
  assert(both.opacity == 0.25 && both.scale == 1 && both.offsetX == 1.5 && both.offsetY == 1 && both.rotate == 15);
  assert(both.rotateX == 30 && both.rotateY == 0 && !TextPoseIsRest(a) && TextPoseIsRest(TextPoseRest));
}

// Every preset is found again by name from its own phase, "None" is the
// empty phase, and a phase no preset makes has no name.
static void testPresetsRoundTrip(void) {
  for (TextMotionPhaseKind kind = TextMotionPhaseIn; kind <= TextMotionPhaseWords; ++kind)
    for (NSString *name in TextMotionPresetNames(kind))
      assert([TextMotionPresetName(TextMotionPreset(name, kind), kind) isEqualToString:name]);
  assert(TextMotionPreset(@"None", TextMotionPhaseIn).isEmpty && !TextMotionPreset(@"Wobble", TextMotionPhaseHold).isEmpty);
  TextMotion *odd = Motion(@{@"in" : @{@"whole" : @[ Fade(0, 1, 333) ]}});
  assert(!TextMotionPresetName(odd.in, TextMotionPhaseIn));
  // Word by Word offers the in phase's entrances, as each word plays them.
  assert([TextMotionPresetNames(TextMotionPhaseWords) isEqualToArray:TextMotionPresetNames(TextMotionPhaseIn)]);
  TextMotionPhase *pop = TextMotionPreset(@"Pop", TextMotionPhaseWords), *inPop = TextMotionPreset(@"Pop", TextMotionPhaseIn);
  assert(!pop.whole.count && pop.word.count == inPop.word.count);
  assert(TextMotionPreset(@"Fade", TextMotionPhaseWords).word.count == TextMotionPreset(@"Fade", TextMotionPhaseIn).whole.count);
}

// Sine and triangle waves swing to their amplitude a quarter of a period in
// and back through 0 at half; noise stays within its amplitude, moves
// smoothly, and differs word to word; a stagger puts each word that far behind
// the one before.
static void testWavesSwing(void) {
  TextWave sine = {TextWaveSine, 2, 1, 0}, triangle = {TextWaveTriangle, 2, 1, 0}, noise = {TextWaveNoise, 2, 1, 0};
  assert(Near(TextWaveAt(sine, 0, 0), 0, 1e-9) && Near(TextWaveAt(sine, 0.25, 0), 2, 1e-9) && Near(TextWaveAt(sine, 0.5, 0), 0, 1e-9));
  assert(Near(TextWaveAt(triangle, 0.25, 0), 2, 1e-9) && Near(TextWaveAt(triangle, 0.5, 0), 0, 1e-9) &&
         Near(TextWaveAt(triangle, 0.125, 0), 1, 1e-9) && Near(TextWaveAt(triangle, 0.75, 0), -2, 1e-9));
  double differ = 0;
  for (int i = 0; i < 200; ++i) {
    double t = i * 0.05;
    CGFloat here = TextWaveAt(noise, t, 0);
    assert(fabs(here) <= 2 && fabs(TextWaveAt(noise, t + 0.01, 0) - here) < 0.1);
    differ += fabs(TextWaveAt(noise, t, 1) - here);
  }
  assert(differ > 20);
  TextWave staggered = {TextWaveSine, 1, 1, 0.1};
  assert(Near(TextWaveAt(staggered, 0.6, 1), TextWaveAt(staggered, 0.5, 0), 1e-9));
  assert(TextWaveAt((TextWave){TextWaveNone, 1, 1, 0}, 0.25, 0) == 0);
}

// The hold phase waits for the in phase, eases in, and eases out again before
// the out phase; a still holds no motion, and a phase the clip turns off
// takes no time.
static void testHoldEasesBetweenPhases(void) {
  assert(TextHoldWeight(1, 0, Both, 0.2, 0.2) == 0);
  assert(TextHoldWeight(0.1, 5, Both, 0.2, 0.2) == 0 && Near(TextHoldWeight(0.2 + TextHoldEase, 5, Both, 0.2, 0.2), 1, 1e-9));
  assert(Near(TextHoldWeight(2.5, 5, Both, 0.2, 0.2), 1, 1e-9) && TextHoldWeight(4.85, 5, Both, 0.2, 0.2) == 0);
  CGFloat rising = TextHoldWeight(0.2 + TextHoldEase / 2, 5, Both, 0.2, 0.2);
  assert(rising > 0.2 && rising < 0.8 && Near(TextHoldWeight(TextHoldEase, 5, (TextMotionPlay){NO, YES}, 0.2, 0.2), 1, 1e-9));
}

// Hold waves move the whole text and each word, opacity and scale about 1 and
// the rest about 0, a stagger setting words apart, and survive JSON whole.
static void testHoldPhaseMovesTheText(void) {
  NSDictionary *json = @{
    @"hold" : @{
      @"whole" : @[ @{@"property" : @"scale", @"wave" : @{@"shape" : @"sine", @"amplitude" : @0.1, @"periodMs" : @1000}} ],
      @"word" : @[ @{@"property" : @"rotate", @"wave" : @{@"shape" : @"sine", @"amplitude" : @3, @"periodMs" : @1000, @"staggerMs" : @250}} ]
    }
  };
  TextMotion *motion = Motion(json);
  assert(Near([motion wholeHoldPoseAt:2.25 weight:1].scale, 1.1, 1e-9) && Near([motion wholeHoldPoseAt:2.25 weight:0.5].scale, 1.05, 1e-9));
  assert(Near([motion holdPoseOfWord:0 at:2.25 weight:1].rotate, 3, 1e-9) && Near([motion holdPoseOfWord:1 at:2.25 weight:1].rotate, 0, 1e-9));
  assert(TextPoseIsRest([motion holdPoseOfWord:0 at:2.25 weight:0]) && motion.in.isEmpty && motion.hold.duration == 0);
  TextMotion *again = Motion(motion.JSONObject);
  assert([again.JSONObject isEqual:motion.JSONObject] && Near([again holdPoseOfWord:1 at:2.5 weight:1].rotate, 3, 1e-9));
  // Keyframes in the hold phase and waves elsewhere are not read.
  TextMotion *misplaced = Motion(@{@"hold" : @{@"whole" : @[ Fade(0, 1, 100) ]},
                                   @"in" : @{@"whole" : @[ @{@"property" : @"rotate", @"wave" : @{@"shape" : @"sine", @"amplitude" : @1}} ]}});
  assert(misplaced.hold.isEmpty && misplaced.in.isEmpty && !misplaced.JSONObject[@"hold"]);
}

// A layer's tracks scale its controls by a factor: its in keyframes from the
// clip's start, its hold waves about 1 as strongly as the hold plays, and its
// out keyframes finishing with the clip; a control with no tracks keeps 1.
// The look's in and out phases last as long as the layers' tracks.
static void testLayerFactors(void) {
  NSDictionary *layerJSON = @{
    @"shader" : @"extrude",
    @"motion" : @{
      @"in" : @[ @{@"value" : @"uDepth", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @0}, @{@"atMs" : @400, @"value" : @1} ]} ],
      @"hold" : @[ @{@"value" : @"uDepth", @"wave" : @{@"shape" : @"sine", @"amplitude" : @0.1, @"periodMs" : @1000}} ],
      @"out" : @[ @{@"value" : @"uDepth", @"keyframes" : @[ @{@"atMs" : @0, @"value" : @1}, @{@"atMs" : @150, @"value" : @0} ]} ]
    }
  };
  TextLook *look = [TextLook lookWithJSONObject:@{@"layers" : @[ layerJSON ]}];
  TextLayerMotion *motion = look.layers[0].motion;
  CGFloat (^factor)(double, CGFloat) = ^CGFloat(double at, CGFloat weight) {
    return [motion factorForValue:@"uDepth" at:at duration:5 play:Both weight:weight];
  };
  assert(Near(factor(0, 0), 0, 1e-9) && Near(factor(0.2, 0), 0.5, 1e-9) && Near(factor(1, 0), 1, 1e-9));
  assert(Near(factor(2.25, 1), 1.1, 1e-9) && Near(factor(5, 0), 0, 1e-9));
  assert([motion factorForValue:@"uFront" at:0 duration:5 play:Both weight:1] == 1);
  const TextMotionPlay neither = {NO, NO};
  assert([motion factorForValue:@"uDepth" at:0 duration:5 play:neither weight:0] == 1);
  assert(Near(look.inDuration, 0.4, 1e-9) && Near(look.outDuration, 0.15, 1e-9));
  TextLook *again = [TextLook lookWithJSONObject:look.JSONObject];
  assert([again.JSONObject isEqual:look.JSONObject] && again.layers[0].motion.hold.count == 1);
  TextLook *plain = [TextLook lookWithJSONObject:@{@"layers" : @[ @{@"shader" : @"face"} ]}];
  assert(!TextLayerMotion.none.JSONObject && !plain.layers[0].JSONObject[@"motion"]);
}

int main(void) {
  @autoreleasepool {
    testEasings();
    testTracksHoldTheirEnds();
    testWordsComeOnTogether();
    testWordByWordPhaseRoundTrips();
    testCharactersCycleAndSpread();
    testOutFinishesWithTheClip();
    testOutFinishesOnTheLastShownFrame();
    testPhasesCanBeTurnedOff();
    testPosesCombine();
    testPresetsRoundTrip();
    testWavesSwing();
    testHoldEasesBetweenPhases();
    testHoldPhaseMovesTheText();
    testLayerFactors();
  }
  puts("MotionTests passed");
  return 0;
}
