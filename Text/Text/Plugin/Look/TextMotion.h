/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// How text comes on and goes off, as data: tracks of keyframes over the
// properties of a pose, for the whole text and for each word. The in phase
// runs from the clip's start; the out phase is timed to finish at its end.
// Words follow one another by `wordDelay`, since a title has no word timings.
// Times are in seconds; offsets are in ems of the type, positive across and
// down; rotation is in degrees, clockwise. `rotateX` and `rotateY` turn a
// piece about its horizontal and vertical axes as a card flips, its top or
// right edge going away at positive turns.

// Where a piece of text is drawn and how solid, at one moment.
typedef struct {
  CGFloat opacity;
  CGFloat scale;
  CGFloat offsetX, offsetY;
  CGFloat rotate;
  CGFloat rotateX, rotateY;
} TextPose;

static const TextPose TextPoseRest = {1, 1, 0, 0, 0, 0, 0};

static inline BOOL TextPoseIsRest(TextPose pose) {
  return pose.opacity == 1 && pose.scale == 1 && pose.offsetX == 0 && pose.offsetY == 0 && pose.rotate == 0 &&
         pose.rotateX == 0 && pose.rotateY == 0;
}

// `pose` with `other` applied as well: opacities and scales multiply,
// offsets and rotations add.
static inline TextPose TextPoseCombined(TextPose pose, TextPose other) {
  return (TextPose){pose.opacity * other.opacity, pose.scale * other.scale,     pose.offsetX + other.offsetX,
                    pose.offsetY + other.offsetY, pose.rotate + other.rotate,   pose.rotateX + other.rotateX,
                    pose.rotateY + other.rotateY};
}

typedef NS_ENUM(NSInteger, TextMotionProperty) {
  TextMotionOpacity,
  TextMotionScale,
  TextMotionOffsetX,
  TextMotionOffsetY,
  TextMotionRotate,
  TextMotionRotateX,
  TextMotionRotateY,
};

typedef NS_ENUM(NSInteger, TextEasing) {
  TextEasingLinear,
  TextEasingIn,
  TextEasingOut,
  TextEasingInOut,
  // Past the keyframe's value and back, by the keyframe's overshoot.
  TextEasingBackOut,
};

// How far along `progress`, 0 to 1, has come once eased.
CGFloat TextEased(TextEasing easing, CGFloat overshoot, CGFloat progress);

// A value at a time, eased into from the keyframe before.
@interface TextKeyframe : NSObject
- (instancetype)initWithTime:(double)time value:(CGFloat)value easing:(TextEasing)easing overshoot:(CGFloat)overshoot;
@property(nonatomic, readonly) double time;
@property(nonatomic, readonly) CGFloat value;
@property(nonatomic, readonly) TextEasing easing;
@property(nonatomic, readonly) CGFloat overshoot;
@end

// One property's keyframes in time order. Before the first it holds the
// first's value, and after the last the last's.
@interface TextMotionTrack : NSObject
- (instancetype)initWithProperty:(TextMotionProperty)property keyframes:(NSArray<TextKeyframe *> *)keyframes;
@property(nonatomic, readonly) TextMotionProperty property;
@property(nonatomic, readonly, copy) NSArray<TextKeyframe *> *keyframes;
@property(nonatomic, readonly) double duration;
- (CGFloat)valueAtTime:(double)time;
@end

// The tracks for the whole text and for each word in one phase.
@interface TextMotionPhase : NSObject
- (instancetype)initWithWhole:(NSArray<TextMotionTrack *> *)whole
                         word:(NSArray<TextMotionTrack *> *)word
                    wordDelay:(double)wordDelay;
@property(nonatomic, readonly, copy) NSArray<TextMotionTrack *> *whole;
@property(nonatomic, readonly, copy) NSArray<TextMotionTrack *> *word;
@property(nonatomic, readonly) double wordDelay;
@property(nonatomic, readonly) BOOL isEmpty;
// How long the phase runs for `wordCount` words.
- (double)durationForWords:(NSUInteger)wordCount;
@end

// Which phases play: a clip can turn either off.
typedef struct {
  BOOL in, out;
} TextMotionPlay;

@interface TextMotion : NSObject
- (instancetype)initWithIn:(TextMotionPhase *)in out:(TextMotionPhase *)out;
// No movement at all.
+ (instancetype)still;
@property(nonatomic, readonly) TextMotionPhase *in;
@property(nonatomic, readonly) TextMotionPhase *out;
// The whole text's pose `elapsed` seconds into a clip `duration` long.
- (TextPose)wholePoseAt:(double)elapsed duration:(double)duration play:(TextMotionPlay)play;
// Word `index` of `count`'s own pose, on top of the whole text's.
- (TextPose)poseOfWord:(NSUInteger)index
                    of:(NSUInteger)count
                    at:(double)elapsed
              duration:(double)duration
                  play:(TextMotionPlay)play;
// A word's in or out phase `since` seconds after it starts, for words that
// come on as they are said or go off as later ones are (TextSpeech.h). With
// no word tracks a word comes on or goes off at once.
- (TextPose)wordInPoseAt:(double)since;
- (TextPose)wordOutPoseAt:(double)since;
@end

NS_ASSUME_NONNULL_END
