/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import <FxPlug/FxPlugSDK.h>
@import MotionTiming;

NS_ASSUME_NONNULL_BEGIN

// Added Motion's swing at its peak at amount 1, as a share of a control's
// range.
extern const double KFMotionShare;

// The transition into a keypose and the motion during the hold after it.
// Duration belongs to the transition, in seconds; amount, speed and seed to
// the Added Motion: amount and speed multiply its Medium strength, a swing of
// KFMotionShare of the control's range, and its Medium pace, Wave once a
// second; the seed sets its phases.
@interface KFPoseTiming : NSObject <NSSecureCoding, NSCopying>
// Half a second in, with Added Motion at its default amount and speed.
+ (instancetype)defaultTiming;
- (instancetype)initWithDuration:(double)duration amount:(double)amount speed:(double)speed seed:(uint32_t)seed;
- (KFPoseTiming *)timingByReplacingDuration:(double)duration;
- (KFPoseTiming *)timingByReplacingAmount:(double)amount;
- (KFPoseTiming *)timingByReplacingSpeed:(double)speed;
- (KFPoseTiming *)timingByReplacingSeed:(uint32_t)seed;
@property(nonatomic, readonly) double duration;
@property(nonatomic, readonly) double amount;
@property(nonatomic, readonly) double speed;
@property(nonatomic, readonly) uint32_t seed;
@end

// The value of a lane's custom parameter at a keyframe: a keypose, the
// values the user set there and how the value arrives at it, a transition
// over `timing.duration` with `easing`, and the Added Motion during the hold
// after it. The host holds the earlier keyframe's value between keyframes;
// the lane moves between keyposes itself (KFSlots.h).
@interface KFPose : NSObject <NSSecureCoding, NSCopying, FxCustomParameterInterpolation_v2>
// No values: a lane no control holds.
+ (instancetype)emptyPose;
// A keypose easing Smooth over the default timing.
+ (instancetype)keyposeWithValues:(NSArray<NSNumber *> *)values;
@property(nonatomic, readonly, copy) NSArray<NSNumber *> *values;
@property(nonatomic, readonly) MTEasing easing;
// How strongly `easing` eases: Gentle, Normal or Strong (MotionTiming.h).
@property(nonatomic, readonly) MTEasingStrength easingStrength;
@property(nonatomic, readonly) MTAddedMotion addedMotion;
@property(nonatomic, readonly) KFPoseTiming *timing;
@property(nonatomic, readonly, getter=isEmpty) BOOL empty;
- (KFPose *)poseByReplacingValues:(NSArray<NSNumber *> *)values;
- (KFPose *)poseByReplacingTiming:(KFPoseTiming *)timing;
- (KFPose *)poseByReplacingEasing:(MTEasing)easing;
- (KFPose *)poseByReplacingEasingStrength:(MTEasingStrength)strength;
- (KFPose *)poseByReplacingAddedMotion:(MTAddedMotion)addedMotion;
@end

NS_ASSUME_NONNULL_END
