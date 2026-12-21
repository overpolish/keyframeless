/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import <FxPlug/FxPlugSDK.h>
@import MotionTiming;

NS_ASSUME_NONNULL_BEGIN

// The transition into a keypose and the motion during the hold after it.
// Duration belongs to the transition, in seconds; amount, speed and seed to
// the Added Motion.
@interface KFPoseTiming : NSObject <NSSecureCoding, NSCopying>
// Half a second in, with Added Motion at its default amount and speed.
+ (instancetype)defaultTiming;
- (instancetype)initWithDuration:(double)duration amount:(double)amount speed:(double)speed seed:(uint32_t)seed;
- (KFPoseTiming *)timingByReplacingDuration:(double)duration;
@property(nonatomic, readonly) double duration;
@property(nonatomic, readonly) double amount;
@property(nonatomic, readonly) double speed;
@property(nonatomic, readonly) uint32_t seed;
@end

// A keyframe of a lane is either a keypose, a value the user set, or the
// start of the transition into one, which the lane places `duration` before
// its keypose so the transition can be retimed in the host's timeline.
typedef NS_ENUM(NSInteger, KFPoseRole) {
  KFPoseRoleKeypose = 0,
  KFPoseRoleStart = 1,
};

// The value of a lane's custom parameter at one keyframe. A keypose carries
// its values and how the value arrives at it; a start carries the keypose it
// begins the transition to, by identifier, and the value held until then.
// The host holds the earlier keyframe's value between keyframes; the lane
// moves between keyposes itself (KFSlots.h).
@interface KFPose : NSObject <NSSecureCoding, NSCopying, FxCustomParameterInterpolation_v2>
// No values: a lane no control holds.
+ (instancetype)emptyPose;
// A new keypose with a fresh identifier, easing Smooth over the default timing.
+ (instancetype)keyposeWithValues:(NSArray<NSNumber *> *)values;
// The start of the transition into `keypose`, holding `values`.
+ (instancetype)startOf:(KFPose *)keypose holding:(NSArray<NSNumber *> *)values;
@property(nonatomic, readonly, copy) NSArray<NSNumber *> *values;
@property(nonatomic, readonly) KFPoseRole role;
// A keypose's own identifier, or for a start the keypose it leads to.
@property(nonatomic, readonly) uint32_t identifier;
@property(nonatomic, readonly) MTEasing easing;
@property(nonatomic, readonly) MTAddedMotion addedMotion;
@property(nonatomic, readonly) KFPoseTiming *timing;
@property(nonatomic, readonly, getter=isEmpty) BOOL empty;
- (KFPose *)poseByReplacingValues:(NSArray<NSNumber *> *)values;
- (KFPose *)poseByReplacingTiming:(KFPoseTiming *)timing;
@end

NS_ASSUME_NONNULL_END
