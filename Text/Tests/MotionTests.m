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
  for (int out = 0; out < 2; ++out)
    for (NSString *name in TextMotionPresetNames(out))
      assert([TextMotionPresetName(TextMotionPreset(name, out), out) isEqualToString:name]);
  assert(TextMotionPreset(@"None", NO).isEmpty);
  TextMotion *odd = Motion(@{@"in" : @{@"whole" : @[ Fade(0, 1, 333) ]}});
  assert(!TextMotionPresetName(odd.in, NO));
}

int main(void) {
  @autoreleasepool {
    testEasings();
    testTracksHoldTheirEnds();
    testWordsComeOnTogether();
    testOutFinishesWithTheClip();
    testOutFinishesOnTheLastShownFrame();
    testPhasesCanBeTurnedOff();
    testPosesCombine();
    testPresetsRoundTrip();
  }
  puts("MotionTests passed");
  return 0;
}
