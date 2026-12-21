/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFPose.h"

static NSString *const KFDurationKey = @"duration", *const KFAmountKey = @"amount", *const KFSpeedKey = @"speed",
                      *const KFSeedKey = @"seed";

const double KFMotionShare = 0.05;

@implementation KFPoseTiming

+ (instancetype)defaultTiming {
  return [[self alloc] initWithDuration:0.5 amount:1 speed:1 seed:0];
}

- (instancetype)initWithDuration:(double)duration amount:(double)amount speed:(double)speed seed:(uint32_t)seed {
  if (!(self = [super init])) return nil;
  _duration = isfinite(duration) && duration > 0 ? duration : 0;
  _amount = isfinite(amount) && amount >= 0 ? amount : 1;
  _speed = isfinite(speed) && speed > 0 ? speed : 1;
  _seed = seed;
  return self;
}

- (KFPoseTiming *)timingByReplacingDuration:(double)duration {
  return [[KFPoseTiming alloc] initWithDuration:duration amount:_amount speed:_speed seed:_seed];
}

- (KFPoseTiming *)timingByReplacingAmount:(double)amount {
  return [[KFPoseTiming alloc] initWithDuration:_duration amount:amount speed:_speed seed:_seed];
}

- (KFPoseTiming *)timingByReplacingSpeed:(double)speed {
  return [[KFPoseTiming alloc] initWithDuration:_duration amount:_amount speed:speed seed:_seed];
}

- (KFPoseTiming *)timingByReplacingSeed:(uint32_t)seed {
  return [[KFPoseTiming alloc] initWithDuration:_duration amount:_amount speed:_speed seed:seed];
}

+ (BOOL)supportsSecureCoding {
  return YES;
}

- (void)encodeWithCoder:(NSCoder *)coder {
  [coder encodeDouble:_duration forKey:KFDurationKey];
  [coder encodeDouble:_amount forKey:KFAmountKey];
  [coder encodeDouble:_speed forKey:KFSpeedKey];
  [coder encodeInt64:_seed forKey:KFSeedKey];
}

// Anything missing or out of range takes the default, as the initialiser does.
- (instancetype)initWithCoder:(NSCoder *)coder {
  double duration = [coder containsValueForKey:KFDurationKey] ? [coder decodeDoubleForKey:KFDurationKey] : 0.5;
  double amount = [coder containsValueForKey:KFAmountKey] ? [coder decodeDoubleForKey:KFAmountKey] : 1;
  double speed = [coder containsValueForKey:KFSpeedKey] ? [coder decodeDoubleForKey:KFSpeedKey] : 1;
  return [self initWithDuration:duration amount:amount speed:speed seed:(uint32_t)[coder decodeInt64ForKey:KFSeedKey]];
}

- (id)copyWithZone:(NSZone *)__unused zone {
  return self;
}

- (BOOL)isEqual:(id)other {
  if (![other isKindOfClass:KFPoseTiming.class]) return NO;
  KFPoseTiming *timing = other;
  return timing.duration == _duration && timing.amount == _amount && timing.speed == _speed && timing.seed == _seed;
}

- (NSUInteger)hash {
  return (NSUInteger)(_duration * 1000) ^ _seed;
}

@end

static NSString *const KFValuesKey = @"values", *const KFEasingKey = @"easing", *const KFStrengthKey = @"easingStrength",
                      *const KFMotionKey = @"addedMotion", *const KFTimingKey = @"timing";

@implementation KFPose

+ (instancetype)poseWithValues:(NSArray<NSNumber *> *)values
                        easing:(MTEasing)easing
                      strength:(MTEasingStrength)strength
                        motion:(MTAddedMotion)motion
                        timing:(KFPoseTiming *)timing {
  KFPose *pose = [[self alloc] init];
  pose->_values = [values copy];
  pose->_easing = easing;
  pose->_easingStrength = strength;
  pose->_addedMotion = motion;
  pose->_timing = timing;
  return pose;
}

+ (instancetype)emptyPose {
  return [self keyposeWithValues:@[]];
}

+ (instancetype)keyposeWithValues:(NSArray<NSNumber *> *)values {
  return [self poseWithValues:values easing:MTEasingSmooth strength:MTEasingStrengthNormal motion:MTAddedMotionNone timing:[KFPoseTiming defaultTiming]];
}

- (BOOL)isEmpty {
  return _values.count == 0;
}

- (KFPose *)poseByReplacingValues:(NSArray<NSNumber *> *)values {
  return [KFPose poseWithValues:values easing:_easing strength:_easingStrength motion:_addedMotion timing:_timing];
}

- (KFPose *)poseByReplacingTiming:(KFPoseTiming *)timing {
  return [KFPose poseWithValues:_values easing:_easing strength:_easingStrength motion:_addedMotion timing:timing];
}

- (KFPose *)poseByReplacingEasing:(MTEasing)easing {
  return [KFPose poseWithValues:_values easing:easing strength:_easingStrength motion:_addedMotion timing:_timing];
}

- (KFPose *)poseByReplacingEasingStrength:(MTEasingStrength)strength {
  return [KFPose poseWithValues:_values easing:_easing strength:strength motion:_addedMotion timing:_timing];
}

- (KFPose *)poseByReplacingAddedMotion:(MTAddedMotion)addedMotion {
  return [KFPose poseWithValues:_values easing:_easing strength:_easingStrength motion:addedMotion timing:_timing];
}

+ (BOOL)supportsSecureCoding {
  return YES;
}

- (void)encodeWithCoder:(NSCoder *)coder {
  [coder encodeObject:_values forKey:KFValuesKey];
  [coder encodeInteger:_easing forKey:KFEasingKey];
  [coder encodeInteger:_easingStrength forKey:KFStrengthKey];
  [coder encodeInteger:_addedMotion forKey:KFMotionKey];
  [coder encodeObject:_timing forKey:KFTimingKey];
}

// A value that does not decode whole is read as no value, so a damaged
// keyframe empties its lane rather than animating something else.
- (instancetype)initWithCoder:(NSCoder *)coder {
  if (!(self = [super init])) return nil;
  NSArray *values = [coder decodeObjectOfClasses:[NSSet setWithObjects:NSArray.class, NSNumber.class, nil] forKey:KFValuesKey];
  KFPoseTiming *timing = [coder decodeObjectOfClass:KFPoseTiming.class forKey:KFTimingKey];
  NSInteger easing = [coder decodeIntegerForKey:KFEasingKey], motion = [coder decodeIntegerForKey:KFMotionKey];
  // Absent from keyposes saved before strengths, where it reads as 0, Normal.
  NSInteger strength = [coder decodeIntegerForKey:KFStrengthKey];
  BOOL numbers = [values isKindOfClass:NSArray.class];
  for (id value in numbers ? values : @[]) numbers = numbers && [value isKindOfClass:NSNumber.class];
  _values = numbers ? [values copy] : @[];
  _easing = easing >= MTEasingSmooth && easing <= MTEasingBounce ? (MTEasing)easing : MTEasingSmooth;
  _easingStrength = strength >= MTEasingStrengthNormal && strength <= MTEasingStrengthStrong ? (MTEasingStrength)strength : MTEasingStrengthNormal;
  _addedMotion = motion >= MTAddedMotionNone && motion <= MTAddedMotionHandheld ? (MTAddedMotion)motion : MTAddedMotionNone;
  _timing = [timing isKindOfClass:KFPoseTiming.class] ? timing : [KFPoseTiming defaultTiming];
  return self;
}

- (id)copyWithZone:(NSZone *)__unused zone {
  return self;
}

- (BOOL)isEqual:(id)other {
  if (![other isKindOfClass:KFPose.class]) return NO;
  KFPose *pose = other;
  return [pose.values isEqualToArray:_values] && pose.easing == _easing && pose.easingStrength == _easingStrength &&
         pose.addedMotion == _addedMotion &&
         [pose.timing isEqual:_timing];
}

- (NSUInteger)hash {
  return _values.hash ^ (NSUInteger)_easing;
}

// The lane samples its keyposes from their own times and values, so between
// keyframes the host holds the earlier one.
- (NSObject<NSSecureCoding, NSCopying> *)interpolateBetween:(NSObject<NSSecureCoding, NSCopying> *)rightValue
                                                 withWeight:(float)weight {
  return weight >= 1 && [rightValue isKindOfClass:KFPose.class] ? rightValue : self;
}

@end
