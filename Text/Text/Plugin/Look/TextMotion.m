/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMotion_Private.h"

CGFloat TextEased(TextEasing easing, CGFloat overshoot, CGFloat progress) {
  switch (easing) {
  case TextEasingLinear:
    return progress;
  case TextEasingIn:
    return progress * progress;
  case TextEasingOut:
    return 1 - (1 - progress) * (1 - progress);
  case TextEasingInOut:
    return progress < 0.5 ? 2 * progress * progress : 1 - 2 * (1 - progress) * (1 - progress);
  case TextEasingBackOut: {
    CGFloat fromEnd = progress - 1;
    return 1 + (overshoot + 1) * fromEnd * fromEnd * fromEnd + overshoot * fromEnd * fromEnd;
  }
  }
  return progress;
}

// Smooth noise in -1...1: random values a unit apart, eased between.
static CGFloat TextNoise(double x, NSUInteger seed) {
  double cell = floor(x), along = x - cell;
  CGFloat (^random)(double) = ^CGFloat(double at) {
    double hashed = sin(at * 127.1 + (double)seed * 311.7) * 43758.5453;
    return (CGFloat)((hashed - floor(hashed)) * 2 - 1);
  };
  double eased = along * along * (3 - 2 * along);
  return random(cell) + (random(cell + 1) - random(cell)) * (CGFloat)eased;
}

CGFloat TextWaveAt(TextWave wave, double time, NSUInteger word) {
  if (wave.shape == TextWaveNone || !(wave.period > 0)) return 0;
  double turns = (time - wave.stagger * (double)word) / wave.period;
  double cycle = turns - floor(turns);
  switch (wave.shape) {
  case TextWaveSine:
    return wave.amplitude * (CGFloat)sin(2 * M_PI * turns);
  case TextWaveTriangle:
    // Rising through 0 at the start of each period, as a sine does.
    return wave.amplitude * (CGFloat)(cycle < 0.25 ? 4 * cycle : cycle < 0.75 ? 2 - 4 * cycle : 4 * cycle - 4);
  case TextWaveNoise:
    return wave.amplitude * TextNoise(time / wave.period, word);
  case TextWaveNone:
    break;
  }
  return 0;
}

CGFloat TextHoldWeight(double elapsed, double duration, TextMotionPlay play, double inLength, double outLength) {
  if (!(duration > 0)) return 0;
  double start = play.in ? inLength : 0, end = duration - (play.out ? outLength : 0);
  double rise = MIN(MAX((elapsed - start) / TextHoldEase, 0), 1), fall = MIN(MAX((end - elapsed) / TextHoldEase, 0), 1);
  double weight = MIN(rise, fall);
  return (CGFloat)(weight * weight * (3 - 2 * weight));
}

@implementation TextKeyframe
- (instancetype)initWithTime:(double)time value:(CGFloat)value easing:(TextEasing)easing overshoot:(CGFloat)overshoot {
  if ((self = [super init])) {
    _time = time;
    _value = value;
    _easing = easing;
    _overshoot = overshoot;
  }
  return self;
}
@end

@implementation TextMotionTrack
- (instancetype)initWithProperty:(TextMotionProperty)property keyframes:(NSArray<TextKeyframe *> *)keyframes {
  if ((self = [super init])) {
    _property = property;
    _keyframes = [keyframes sortedArrayUsingComparator:^NSComparisonResult(TextKeyframe *a, TextKeyframe *b) {
      return a.time < b.time ? NSOrderedAscending : a.time > b.time ? NSOrderedDescending : NSOrderedSame;
    }];
  }
  return self;
}

- (instancetype)initWithProperty:(TextMotionProperty)property wave:(TextWave)wave {
  if ((self = [super init])) {
    _property = property;
    _keyframes = @[];
    _wave = wave;
  }
  return self;
}

- (instancetype)initWithValue:(NSString *)valueName keyframes:(NSArray<TextKeyframe *> *)keyframes {
  if ((self = [self initWithProperty:TextMotionOpacity keyframes:keyframes])) _valueName = [valueName copy];
  return self;
}

- (instancetype)initWithValue:(NSString *)valueName wave:(TextWave)wave {
  if ((self = [self initWithProperty:TextMotionOpacity wave:wave])) _valueName = [valueName copy];
  return self;
}

- (double)duration {
  return self.keyframes.lastObject.time;
}

- (CGFloat)valueAtTime:(double)time {
  TextKeyframe *previous = self.keyframes.firstObject;
  if (!previous) return 0;
  if (time <= previous.time) return previous.value;
  for (TextKeyframe *next in self.keyframes) {
    if (next.time < time) {
      previous = next;
      continue;
    }
    double span = next.time - previous.time;
    CGFloat progress = span > 0 ? (CGFloat)((time - previous.time) / span) : 1;
    return previous.value + (next.value - previous.value) * TextEased(next.easing, next.overshoot, progress);
  }
  return self.keyframes.lastObject.value;
}
@end

double TextTracksDuration(NSArray<TextMotionTrack *> *tracks) {
  double duration = 0;
  for (TextMotionTrack *track in tracks) duration = MAX(duration, track.duration);
  return duration;
}

// Each track sets its own property; a property no track moves stays at rest.
TextPose TextPoseOfTracks(NSArray<TextMotionTrack *> *tracks, double time) {
  TextPose pose = TextPoseRest;
  for (TextMotionTrack *track in tracks) {
    CGFloat value = [track valueAtTime:time];
    switch (track.property) {
    case TextMotionOpacity:
      pose.opacity = MIN(MAX(value, 0), 1);
      break;
    case TextMotionScale:
      pose.scale = MAX(value, 0);
      break;
    case TextMotionOffsetX:
      pose.offsetX = value;
      break;
    case TextMotionOffsetY:
      pose.offsetY = value;
      break;
    case TextMotionRotate:
      pose.rotate = value;
      break;
    case TextMotionRotateX:
      pose.rotateX = value;
      break;
    case TextMotionRotateY:
      pose.rotateY = value;
      break;
    }
  }
  return pose;
}

// The hold phase's waves at `weight`, for word `word`: opacity and scale swing
// about 1 and multiply, offsets and turns add.
TextPose TextPoseOfWaves(NSArray<TextMotionTrack *> *tracks, double time, NSUInteger word, CGFloat weight) {
  TextPose pose = TextPoseRest;
  if (weight <= 0) return pose;
  for (TextMotionTrack *track in tracks) {
    CGFloat value = weight * TextWaveAt(track.wave, time, word);
    switch (track.property) {
    case TextMotionOpacity:
      pose.opacity = MIN(MAX(pose.opacity * (1 + value), 0), 1);
      break;
    case TextMotionScale:
      pose.scale = MAX(pose.scale * (1 + value), 0);
      break;
    case TextMotionOffsetX:
      pose.offsetX += value;
      break;
    case TextMotionOffsetY:
      pose.offsetY += value;
      break;
    case TextMotionRotate:
      pose.rotate += value;
      break;
    case TextMotionRotateX:
      pose.rotateX += value;
      break;
    case TextMotionRotateY:
      pose.rotateY += value;
      break;
    }
  }
  return pose;
}

@implementation TextMotionPhase
- (instancetype)initWithWhole:(NSArray<TextMotionTrack *> *)whole
                         word:(NSArray<TextMotionTrack *> *)word
                    character:(TextCharacterTracks *)character {
  if ((self = [super init])) {
    _whole = [whole copy];
    _word = [word copy];
    _character = character;
  }
  return self;
}

- (BOOL)isEmpty {
  return !self.whole.count && !self.word.count && self.character.isEmpty;
}

- (double)duration {
  return MAX(MAX(TextTracksDuration(self.whole), TextTracksDuration(self.word)), self.character.duration);
}
@end

@implementation TextMotion
- (instancetype)initWithIn:(TextMotionPhase *)in
                     words:(TextMotionPhase *)words
                      hold:(TextMotionPhase *)hold
                       out:(TextMotionPhase *)out {
  if ((self = [super init])) {
    _in = in;
    _words = words;
    _hold = hold;
    _out = out;
  }
  return self;
}

+ (instancetype)still {
  TextMotionPhase *none = [[TextMotionPhase alloc] initWithWhole:@[] word:@[] character:TextCharacterTracks.none];
  return [[self alloc] initWithIn:none words:none hold:none out:none];
}

- (TextPose)wholeHoldPoseAt:(double)elapsed weight:(CGFloat)weight {
  return TextPoseOfWaves(self.hold.whole, elapsed, 0, weight);
}

- (TextPose)holdPoseOfWord:(NSUInteger)word at:(double)elapsed weight:(CGFloat)weight {
  return TextPoseOfWaves(self.hold.word, elapsed, word, weight);
}

// The out phase finishes as the clip does.
- (TextPose)wholePoseAt:(double)elapsed duration:(double)duration play:(TextMotionPlay)play {
  TextPose pose = play.in ? TextPoseOfTracks(self.in.whole, elapsed) : TextPoseRest;
  if (play.out) {
    double start = duration - TextTracksDuration(self.out.whole);
    pose = TextPoseCombined(pose, TextPoseOfTracks(self.out.whole, elapsed - start));
  }
  return pose;
}

- (TextPose)wordInPoseAt:(double)since {
  if (self.in.word.count) return TextPoseOfTracks(self.in.word, since);
  if (self.in.whole.count) return TextPoseOfTracks(self.in.whole, since);
  TextPose pose = TextPoseRest;
  if (since < 0) pose.opacity = 0;
  return pose;
}

- (TextPose)wordByWordPoseAt:(double)since {
  TextPose pose = TextPoseOfTracks(self.words.word, since);
  if (since < 0) pose.opacity = 0;
  return pose;
}

- (TextPose)wordOutPoseAt:(double)since {
  if (self.out.word.count) return TextPoseOfTracks(self.out.word, since);
  TextPose pose = TextPoseRest;
  if (since >= 0) pose.opacity = 0;
  return pose;
}

// The words' out phase finishes as the clip does.
- (TextPose)wordPoseAt:(double)elapsed duration:(double)duration play:(TextMotionPlay)play {
  TextPose pose = play.in ? TextPoseOfTracks(self.in.word, elapsed) : TextPoseRest;
  if (play.out && self.out.word.count)
    pose = TextPoseCombined(pose, TextPoseOfTracks(self.out.word, elapsed - (duration - TextTracksDuration(self.out.word))));
  return pose;
}
@end
