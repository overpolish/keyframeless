/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "InspectorHost.h"

@implementation InspectorHost
- (instancetype)init {
  if ((self = [super init])) {
    _values = [NSMutableDictionary dictionary];
    _sliderMaximums = [NSMutableDictionary dictionary];
    _flags = [NSMutableDictionary dictionary];
    _keyframes = [NSMutableDictionary dictionary];
    _time = CMTimeMake(1, 1);
  }
  return self;
}
- (id)apiForProtocol:(Protocol *)protocol {
  return self;
}
- (void)startAction:(id)sender {
  self.actionDepth++;
}
- (void)endAction:(id)sender {
  self.actionDepth--;
}
- (CMTime)currentTime {
  return self.time;
}
- (NSMutableArray<NSMutableArray<NSNumber *> *> *)keysOf:(NSUInteger)parameterID {
  return self.keyframes[@(parameterID)];
}
- (NSMutableArray<NSNumber *> *)keyAt:(CMTime)time of:(NSUInteger)parameterID {
  for (NSMutableArray<NSNumber *> *key in [self keysOf:parameterID])
    if (fabs(key[0].doubleValue - CMTimeGetSeconds(time)) < 1e-6) return key;
  return nil;
}
- (BOOL)startUndoGroup:(NSString *)name {
  self.undoDepth++;
  self.undoName = name;
  return YES;
}
- (BOOL)endUndoGroup {
  self.undoDepth--;
  return YES;
}
- (BOOL)write:(id)value to:(UInt32)parameterID {
  self.writes++;
  self.depthAtWrite = self.actionDepth;
  self.undoDepthAtWrite = self.undoDepth;
  if (self.refuseWrites || !self.values[@(parameterID)]) return NO;
  self.values[@(parameterID)] = value;
  return YES;
}
- (BOOL)getStringParameterValue:(NSString **)string fromParameter:(UInt32)parameterID {
  id value = self.values[@(parameterID)];
  if (![value isKindOfClass:NSString.class]) return NO;
  *string = value;
  return YES;
}
- (BOOL)setStringParameterValue:(NSString *)string toParameter:(UInt32)parameterID {
  return [self write:string to:parameterID];
}
- (BOOL)getIntValue:(int *)value fromParameter:(UInt32)parameterID atTime:(CMTime)time {
  NSArray<NSMutableArray<NSNumber *> *> *keys = [self keysOf:parameterID];
  if (keys.count) {
    NSNumber *found = keys.firstObject[1];
    for (NSArray<NSNumber *> *key in keys)
      if (key[0].doubleValue <= CMTimeGetSeconds(time) + 1e-6) found = key[1];
    *value = found.intValue;
    return YES;
  }
  id stored = self.values[@(parameterID)];
  if (![stored isKindOfClass:NSNumber.class]) return NO;
  *value = [stored intValue];
  return YES;
}
- (BOOL)setIntValue:(int)value toParameter:(UInt32)parameterID atTime:(CMTime)time {
  NSMutableArray<NSNumber *> *key = [self keyAt:time of:parameterID];
  if (key) {
    self.writes++;
    if (self.refuseWrites) return NO;
    key[1] = @(value);
    return YES;
  }
  return [self write:@(value) to:parameterID];
}
- (NSError *)channelCount:(NSUInteger *)count forParameter:(NSUInteger)parameterID {
  *count = 1;
  return nil;
}
- (NSError *)keyframeCount:(NSUInteger *)count forParameter:(NSUInteger)parameterID andChannel:(NSUInteger)channelIndex {
  self.keyframeQueries++;
  if (NSThread.isMainThread) self.mainThreadKeyframeQueries++;
  *count = [self keysOf:parameterID].count;
  return nil;
}
- (NSError *)keyframe:(FxKeyframe *)keyframe
         forParameter:(NSUInteger)parameterID
              channel:(NSUInteger)channelIndex
             andIndex:(NSUInteger)keyframeIndex {
  NSArray *keys = [self keysOf:parameterID];
  if (keyframeIndex >= keys.count) return [NSError errorWithDomain:@"InspectorHost" code:1 userInfo:nil];
  memset(keyframe, 0, sizeof *keyframe);
  keyframe->version = 1;
  keyframe->time = CMTimeMakeWithSeconds([keys[keyframeIndex][0] doubleValue], 600);
  return nil;
}
- (NSError *)setKeyframeIndex:(NSUInteger)keyframeIndex
                 withKeyframe:(const FxKeyframe *)keyframe
                 forParameter:(NSUInteger)parameterID
                   andChannel:(NSUInteger)channelIndex {
  return nil;
}
// A new keyframe takes the value the parameter has at its time.
- (NSError *)addKeyframe:(const FxKeyframe *)keyframe toParameter:(NSUInteger)parameterID andChannel:(NSUInteger)channelIndex {
  int value = 0;
  [self getIntValue:&value fromParameter:(UInt32)parameterID atTime:keyframe->time];
  NSMutableArray *keys = [self keysOf:parameterID] ?: [NSMutableArray array];
  self.keyframes[@(parameterID)] = keys;
  [keys addObject:[@[ @(CMTimeGetSeconds(keyframe->time)), @(value) ] mutableCopy]];
  [keys sortUsingComparator:^NSComparisonResult(NSArray *a, NSArray *b) {
    return [a[0] compare:b[0]];
  }];
  return nil;
}
- (NSError *)removeKeyframeAtIndex:(NSUInteger)keyframeIndex fromParameter:(NSUInteger)parameterID andChannel:(NSUInteger)channelIndex {
  NSMutableArray *keys = [self keysOf:parameterID];
  if (keyframeIndex >= keys.count) return [NSError errorWithDomain:@"InspectorHost" code:1 userInfo:nil];
  // The value where the keyframes leave off stays as the parameter's own.
  if (keys.count == 1) self.values[@(parameterID)] = keys[0][1];
  [keys removeObjectAtIndex:keyframeIndex];
  return nil;
}
- (NSError *)removeAllKeyframesForParameter:(NSUInteger)parameterID andChannel:(NSUInteger)channelIndex {
  [[self keysOf:parameterID] removeAllObjects];
  return nil;
}
- (NSError *)parameter:(NSUInteger)parameterID channel:(NSUInteger)channelIndex hasKeyframe:(BOOL *)hasKeyframe atTime:(CMTime)time {
  self.keyframeQueries++;
  if (NSThread.isMainThread) self.mainThreadKeyframeQueries++;
  *hasKeyframe = [self keyAt:time of:parameterID] != nil;
  return nil;
}
- (NSError *)keyframe:(FxKeyframe *)keyframe
       atOrBeforeTime:(CMTime)time
        fromParameter:(NSUInteger)parameterID
           andChannel:(NSUInteger)channelIndex {
  return [NSError errorWithDomain:@"InspectorHost" code:1 userInfo:nil];
}
- (NSError *)keyframe:(FxKeyframe *)keyframe
        atOrAfterTime:(CMTime)time
        fromParameter:(NSUInteger)parameterID
           andChannel:(NSUInteger)channelIndex {
  return [NSError errorWithDomain:@"InspectorHost" code:1 userInfo:nil];
}
- (BOOL)getBoolValue:(BOOL *)value fromParameter:(UInt32)parameterID atTime:(CMTime)time {
  id stored = self.values[@(parameterID)];
  if (![stored isKindOfClass:NSNumber.class]) return NO;
  *value = [stored boolValue];
  return YES;
}
- (BOOL)setBoolValue:(BOOL)value toParameter:(UInt32)parameterID atTime:(CMTime)time {
  return [self write:@(value) to:parameterID];
}
- (BOOL)setParameterFlags:(FxParameterFlags)flags toParameter:(UInt32)parameterID {
  self.flags[@(parameterID)] = @(flags);
  return YES;
}
- (NSError *)setParameter:(UInt32)parameterID
               intMinimum:(int)min
                  maximum:(int)max
            sliderMinimum:(int)sliderMin
            sliderMaximum:(int)sliderMax {
  self.rangeChanges++;
  self.sliderMaximums[@(parameterID)] = @(sliderMax);
  return nil;
}
@end
