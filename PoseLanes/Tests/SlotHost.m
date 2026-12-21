/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "SlotHost.h"

@implementation SlotHost

- (instancetype)init {
  if ((self = [super init])) {
    _values = [NSMutableDictionary dictionary];
    _flags = [NSMutableDictionary dictionary];
    _names = [NSMutableDictionary dictionary];
    _keyframes = [NSMutableDictionary dictionary];
  }
  return self;
}

- (id)apiForProtocol:(Protocol *)__unused protocol {
  return self;
}

- (void)sort:(UInt32)parameter {
  [self.keyframes[@(parameter)] sortUsingComparator:^NSComparisonResult(NSArray *x, NSArray *y) {
    return [x[0] compare:y[0]];
  }];
}

- (void)move:(UInt32)parameter from:(double)from to:(double)to {
  for (NSMutableArray *key in self.keyframes[@(parameter)])
    if (fabs([key[0] doubleValue] - from) < 1e-6) key[0] = @(to);
  [self sort:parameter];
}

- (NSArray<NSNumber *> *)timesOf:(UInt32)parameter {
  NSMutableArray<NSNumber *> *times = [NSMutableArray array];
  for (NSArray *key in self.keyframes[@(parameter)]) [times addObject:key[0]];
  return times;
}

- (id)heldValueOf:(NSUInteger)parameter at:(CMTime)time {
  NSArray<NSMutableArray *> *keys = self.keyframes[@(parameter)];
  if (!keys.count) return self.values[@(parameter)];
  id held = keys.firstObject[1];
  for (NSArray *key in keys)
    if ([key[0] doubleValue] <= CMTimeGetSeconds(time) + 1e-6) held = key[1];
  return held;
}

- (BOOL)getStringParameterValue:(NSString **)string fromParameter:(UInt32)parameterID {
  id value = self.values[@(parameterID)];
  if (![value isKindOfClass:NSString.class]) return NO;
  *string = value;
  return YES;
}

- (BOOL)setStringParameterValue:(NSString *)string toParameter:(UInt32)parameterID {
  if (self.refuseWrites || !self.values[@(parameterID)]) return NO;
  self.values[@(parameterID)] = string;
  return YES;
}

- (BOOL)getCustomParameterValue:(NSObject<NSSecureCoding, NSCopying> **)value
                  fromParameter:(UInt32)parameterID
                         atTime:(CMTime)time {
  id held = [self heldValueOf:parameterID at:time];
  if (!held) return NO;
  *value = held;
  return YES;
}

- (BOOL)setCustomParameterValue:(NSObject<NSSecureCoding, NSCopying> *)value
                    toParameter:(UInt32)parameterID
                         atTime:(CMTime)time {
  if (self.refuseWrites) return NO;
  NSMutableArray<NSMutableArray *> *keys = self.keyframes[@(parameterID)];
  if (!keys.count) {
    self.values[@(parameterID)] = value;
    return YES;
  }
  double seconds = CMTimeGetSeconds(time);
  for (NSMutableArray *key in keys)
    if (fabs([key[0] doubleValue] - seconds) < 1e-6) {
      key[1] = value;
      return YES;
    }
  [keys addObject:[@[ @(seconds), value ] mutableCopy]];
  [self sort:parameterID];
  return YES;
}

- (BOOL)setParameterFlags:(FxParameterFlags)flags toParameter:(UInt32)parameterID {
  self.flags[@(parameterID)] = @(flags);
  return YES;
}

- (NSError *)setParameter:(UInt32)parameterID name:(NSString *)name {
  self.names[@(parameterID)] = name;
  return nil;
}

- (NSError *)keyframeCount:(NSUInteger *)count forParameter:(NSUInteger)parameterID andChannel:(NSUInteger)__unused channel {
  *count = self.keyframes[@(parameterID)].count;
  return nil;
}

- (NSError *)keyframe:(FxKeyframe *)keyframe forParameter:(NSUInteger)parameterID channel:(NSUInteger)__unused channel andIndex:(NSUInteger)index {
  NSArray<NSMutableArray *> *keys = self.keyframes[@(parameterID)];
  if (index >= keys.count) return [NSError errorWithDomain:@"SlotHost" code:1 userInfo:nil];
  keyframe->time = CMTimeMakeWithSeconds([keys[index][0] doubleValue], 6000);
  return nil;
}

- (NSError *)addKeyframe:(const FxKeyframe *)keyframe toParameter:(NSUInteger)parameterID andChannel:(NSUInteger)__unused channel {
  id held = [self heldValueOf:parameterID at:keyframe->time];
  if (!held || self.refuseWrites) return [NSError errorWithDomain:@"SlotHost" code:1 userInfo:nil];
  if (!self.keyframes[@(parameterID)]) self.keyframes[@(parameterID)] = [NSMutableArray array];
  [self.keyframes[@(parameterID)] addObject:[@[ @(CMTimeGetSeconds(keyframe->time)), held ] mutableCopy]];
  [self sort:(UInt32)parameterID];
  return nil;
}

- (NSError *)removeKeyframeAtIndex:(NSUInteger)index fromParameter:(NSUInteger)parameterID andChannel:(NSUInteger)__unused channel {
  NSMutableArray<NSMutableArray *> *keys = self.keyframes[@(parameterID)];
  if (index >= keys.count || self.refuseWrites) return [NSError errorWithDomain:@"SlotHost" code:1 userInfo:nil];
  [keys removeObjectAtIndex:index];
  return nil;
}

- (void)frameDuration:(CMTime *)frameDuration {
  *frameDuration = CMTimeMake(1, 30);
}

- (void)startTimeForEffect:(CMTime *)startTime {
  *startTime = CMTimeMakeWithSeconds(self.clipStart, 600);
}

- (void)durationTimeForEffect:(CMTime *)duration {
  *duration = CMTimeMakeWithSeconds(self.clipDuration > 0 ? self.clipDuration : 10, 600);
}

@end
