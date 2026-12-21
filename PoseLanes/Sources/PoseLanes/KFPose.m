/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFPose.h"

static NSString *const KFDurationKey = @"duration", *const KFAmountKey = @"amount", *const KFSpeedKey = @"speed",
                      *const KFSeedKey = @"seed";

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

static NSString *const KFValuesKey = @"values", *const KFRoleKey = @"role", *const KFIdentifierKey = @"identifier",
                      *const KFEasingKey = @"easing", *const KFMotionKey = @"addedMotion", *const KFTimingKey = @"timing";

@implementation KFPose

+ (instancetype)poseWithValues:(NSArray<NSNumber *> *)values
                          role:(KFPoseRole)role
                    identifier:(uint32_t)identifier
                        easing:(MTEasing)easing
                        motion:(MTAddedMotion)motion
                        timing:(KFPoseTiming *)timing {
  KFPose *pose = [[self alloc] init];
  pose->_values = [values copy];
  pose->_role = role;
  pose->_identifier = identifier;
  pose->_easing = easing;
  pose->_addedMotion = motion;
  pose->_timing = timing;
  return pose;
}

+ (instancetype)emptyPose {
  return [self poseWithValues:@[] role:KFPoseRoleKeypose identifier:0 easing:MTEasingSmooth motion:MTAddedMotionNone
                       timing:[KFPoseTiming defaultTiming]];
}

// Zero names no keypose, so a start can always tell its keypose apart.
+ (instancetype)keyposeWithValues:(NSArray<NSNumber *> *)values {
  return [self poseWithValues:values role:KFPoseRoleKeypose identifier:arc4random_uniform(UINT32_MAX) + 1
                       easing:MTEasingSmooth motion:MTAddedMotionNone timing:[KFPoseTiming defaultTiming]];
}

+ (instancetype)startOf:(KFPose *)keypose holding:(NSArray<NSNumber *> *)values {
  return [self poseWithValues:values role:KFPoseRoleStart identifier:keypose.identifier easing:MTEasingSmooth
                       motion:MTAddedMotionNone timing:[KFPoseTiming defaultTiming]];
}

- (BOOL)isEmpty {
  return _values.count == 0;
}

- (KFPose *)poseByReplacingValues:(NSArray<NSNumber *> *)values {
  return [KFPose poseWithValues:values role:_role identifier:_identifier easing:_easing motion:_addedMotion timing:_timing];
}

- (KFPose *)poseByReplacingTiming:(KFPoseTiming *)timing {
  return [KFPose poseWithValues:_values role:_role identifier:_identifier easing:_easing motion:_addedMotion timing:timing];
}

+ (BOOL)supportsSecureCoding {
  return YES;
}

- (void)encodeWithCoder:(NSCoder *)coder {
  [coder encodeObject:_values forKey:KFValuesKey];
  [coder encodeInteger:_role forKey:KFRoleKey];
  [coder encodeInt64:_identifier forKey:KFIdentifierKey];
  [coder encodeInteger:_easing forKey:KFEasingKey];
  [coder encodeInteger:_addedMotion forKey:KFMotionKey];
  [coder encodeObject:_timing forKey:KFTimingKey];
}

// A value that does not decode whole is read as no value, so a damaged
// keyframe empties its lane rather than animating something else.
- (instancetype)initWithCoder:(NSCoder *)coder {
  if (!(self = [super init])) return nil;
  NSArray *values = [coder decodeObjectOfClasses:[NSSet setWithObjects:NSArray.class, NSNumber.class, nil] forKey:KFValuesKey];
  KFPoseTiming *timing = [coder decodeObjectOfClass:KFPoseTiming.class forKey:KFTimingKey];
  NSInteger role = [coder decodeIntegerForKey:KFRoleKey], easing = [coder decodeIntegerForKey:KFEasingKey];
  NSInteger motion = [coder decodeIntegerForKey:KFMotionKey];
  BOOL numbers = [values isKindOfClass:NSArray.class];
  for (id value in numbers ? values : @[]) numbers = numbers && [value isKindOfClass:NSNumber.class];
  _values = numbers ? [values copy] : @[];
  _role = role == KFPoseRoleStart ? KFPoseRoleStart : KFPoseRoleKeypose;
  _identifier = (uint32_t)[coder decodeInt64ForKey:KFIdentifierKey];
  _easing = easing >= MTEasingSmooth && easing <= MTEasingBounce ? (MTEasing)easing : MTEasingSmooth;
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
  return [pose.values isEqualToArray:_values] && pose.role == _role && pose.identifier == _identifier &&
         pose.easing == _easing && pose.addedMotion == _addedMotion && [pose.timing isEqual:_timing];
}

- (NSUInteger)hash {
  return _identifier ^ (NSUInteger)_role;
}

// The lane samples its keyposes from their own times and values, so between
// keyframes the host holds the earlier one.
- (NSObject<NSSecureCoding, NSCopying> *)interpolateBetween:(NSObject<NSSecureCoding, NSCopying> *)rightValue
                                                 withWeight:(float)weight {
  return weight >= 1 && [rightValue isKindOfClass:KFPose.class] ? rightValue : self;
}

@end
