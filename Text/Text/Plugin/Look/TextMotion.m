/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMotion.h"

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

static double TextTracksDuration(NSArray<TextMotionTrack *> *tracks) {
  double duration = 0;
  for (TextMotionTrack *track in tracks) duration = MAX(duration, track.duration);
  return duration;
}

// Each track sets its own property; a property no track moves stays at rest.
static TextPose TextPoseOfTracks(NSArray<TextMotionTrack *> *tracks, double time) {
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

@implementation TextMotionPhase
- (instancetype)initWithWhole:(NSArray<TextMotionTrack *> *)whole
                         word:(NSArray<TextMotionTrack *> *)word
                    wordDelay:(double)wordDelay {
  if ((self = [super init])) {
    _whole = [whole copy];
    _word = [word copy];
    _wordDelay = MAX(wordDelay, 0);
  }
  return self;
}

- (BOOL)isEmpty {
  return !self.whole.count && !self.word.count;
}

- (double)durationForWords:(NSUInteger)wordCount {
  double words = self.word.count && wordCount ? self.wordDelay * (wordCount - 1) + TextTracksDuration(self.word) : 0;
  return MAX(TextTracksDuration(self.whole), words);
}
@end

@implementation TextMotion
- (instancetype)initWithIn:(TextMotionPhase *)in out:(TextMotionPhase *)out {
  if ((self = [super init])) {
    _in = in;
    _out = out;
  }
  return self;
}

+ (instancetype)still {
  TextMotionPhase *none = [[TextMotionPhase alloc] initWithWhole:@[] word:@[] wordDelay:0];
  return [[self alloc] initWithIn:none out:none];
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
  TextPose pose = TextPoseRest;
  if (since < 0) pose.opacity = 0;
  return pose;
}

- (TextPose)wordOutPoseAt:(double)since {
  if (self.out.word.count) return TextPoseOfTracks(self.out.word, since);
  TextPose pose = TextPoseRest;
  if (since >= 0) pose.opacity = 0;
  return pose;
}

// Words go off in the order they came on, the last finishing with the clip.
- (TextPose)poseOfWord:(NSUInteger)index
                    of:(NSUInteger)count
                    at:(double)elapsed
              duration:(double)duration
                  play:(TextMotionPlay)play {
  TextPose pose = play.in ? TextPoseOfTracks(self.in.word, elapsed - self.in.wordDelay * index) : TextPoseRest;
  if (play.out && self.out.word.count && count) {
    double start = duration - (self.out.wordDelay * (count - 1) + TextTracksDuration(self.out.word));
    pose = TextPoseCombined(pose, TextPoseOfTracks(self.out.word, elapsed - start - self.out.wordDelay * index));
  }
  return pose;
}
@end
