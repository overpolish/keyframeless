/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "InspectorHost.h"

#import "TextSaidWordValue.h"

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
- (NSMutableArray<NSMutableArray *> *)keysOf:(NSUInteger)parameterID {
  return self.keyframes[@(parameterID)];
}
// Said Word's values are kept as its words.
static id InspectorCustomValue(id stored) {
  return [stored isKindOfClass:NSNumber.class] ? [TextSaidWordValue valueWithWord:[stored intValue]] : stored;
}
static id InspectorStoredValue(id value) {
  return [value isKindOfClass:TextSaidWordValue.class] ? @(((TextSaidWordValue *)value).word) : value;
}
- (id)heldValueOf:(UInt32)parameterID at:(CMTime)time {
  NSArray<NSMutableArray *> *keys = [self keysOf:parameterID];
  id stored = self.values[@(parameterID)];
  if (keys.count) {
    stored = keys.firstObject[1];
    for (NSArray *key in keys)
      if ([key[0] doubleValue] <= CMTimeGetSeconds(time) + 1e-6) stored = key[1];
  }
  return stored;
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
  id stored = self.values[@(parameterID)];
  if (![stored isKindOfClass:NSNumber.class]) return NO;
  *value = [stored intValue];
  return YES;
}
- (BOOL)setIntValue:(int)value toParameter:(UInt32)parameterID atTime:(CMTime)time {
  return [self write:@(value) to:parameterID];
}
- (BOOL)getFloatValue:(double *)value fromParameter:(UInt32)parameterID atTime:(CMTime)time {
  id stored = self.values[@(parameterID)];
  if (![stored isKindOfClass:NSNumber.class]) return NO;
  *value = [stored doubleValue];
  return YES;
}
- (BOOL)setFloatValue:(double)value toParameter:(UInt32)parameterID atTime:(CMTime)time {
  return [self write:@(value) to:parameterID];
}
- (BOOL)getRedValue:(double *)red
         greenValue:(double *)green
          blueValue:(double *)blue
         alphaValue:(double *)alpha
      fromParameter:(UInt32)parameterID
             atTime:(CMTime)time {
  NSArray<NSNumber *> *stored = self.values[@(parameterID)];
  if (![stored isKindOfClass:NSArray.class] || stored.count != 4) return NO;
  *red = stored[0].doubleValue;
  *green = stored[1].doubleValue;
  *blue = stored[2].doubleValue;
  *alpha = stored[3].doubleValue;
  return YES;
}
- (BOOL)getXValue:(double *)x YValue:(double *)y fromParameter:(UInt32)parameterID atTime:(CMTime)time {
  NSArray<NSNumber *> *stored = self.values[@(parameterID)];
  if (![stored isKindOfClass:NSArray.class] || stored.count != 2) return NO;
  *x = stored[0].doubleValue;
  *y = stored[1].doubleValue;
  return YES;
}
- (BOOL)getCustomParameterValue:(NSObject<NSSecureCoding, NSCopying> **)value
                  fromParameter:(UInt32)parameterID
                         atTime:(CMTime)time {
  id stored = [self heldValueOf:parameterID at:time];
  if (!stored) return NO;
  *value = InspectorCustomValue(stored);
  return YES;
}
- (BOOL)setCustomParameterValue:(NSObject<NSSecureCoding, NSCopying> *)value
                    toParameter:(UInt32)parameterID
                         atTime:(CMTime)time {
  id word = InspectorStoredValue(value);
  NSMutableArray<NSMutableArray *> *keys = [self keysOf:parameterID];
  if (!keys.count) return [self write:word to:parameterID];
  self.writes++;
  self.depthAtWrite = self.actionDepth;
  self.undoDepthAtWrite = self.undoDepth;
  if (self.refuseWrites) return NO;
  double seconds = CMTimeGetSeconds(time);
  for (NSMutableArray *key in keys)
    if (fabs([key[0] doubleValue] - seconds) < 1e-6) {
      key[1] = word;
      return YES;
    }
  [keys addObject:[@[ @(seconds), word ] mutableCopy]];
  [keys sortUsingComparator:^NSComparisonResult(NSArray *x, NSArray *y) {
    return [x[0] compare:y[0]];
  }];
  return YES;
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
- (BOOL)getParameterFlags:(FxParameterFlags *)flags fromParameter:(UInt32)parameterID {
  *flags = (FxParameterFlags)self.flags[@(parameterID)].unsignedIntValue;
  return YES;
}
- (BOOL)setParameterFlags:(FxParameterFlags)flags toParameter:(UInt32)parameterID {
  self.flags[@(parameterID)] = @(flags);
  return YES;
}
- (NSError *)parameter:(UInt32)parameterID name:(NSString **)name {
  *name = self.names[@(parameterID)] ?: @"";
  return nil;
}
- (NSError *)keyframeCount:(NSUInteger *)count forParameter:(NSUInteger)parameterID andChannel:(NSUInteger)channel {
  self.keyframeCalls++;
  *count = [self keysOf:parameterID].count;
  return nil;
}
- (NSError *)keyframe:(FxKeyframe *)keyframe forParameter:(NSUInteger)parameterID channel:(NSUInteger)channel andIndex:(NSUInteger)index {
  self.keyframeCalls++;
  NSArray<NSMutableArray *> *keys = [self keysOf:parameterID];
  if (index >= keys.count) return [NSError errorWithDomain:@"InspectorHost" code:1 userInfo:nil];
  keyframe->time = CMTimeMakeWithSeconds([keys[index][0] doubleValue], 600);
  return nil;
}
- (NSError *)addKeyframe:(const FxKeyframe *)keyframe toParameter:(NSUInteger)parameterID andChannel:(NSUInteger)channel {
  self.keyframeCalls++;
  id held = [self heldValueOf:(UInt32)parameterID at:keyframe->time];
  if (!held) return [NSError errorWithDomain:@"InspectorHost" code:1 userInfo:nil];
  if (!self.keyframes[@(parameterID)]) self.keyframes[@(parameterID)] = [NSMutableArray array];
  [self.keyframes[@(parameterID)] addObject:[@[ @(CMTimeGetSeconds(keyframe->time)), held ] mutableCopy]];
  [self.keyframes[@(parameterID)] sortUsingComparator:^NSComparisonResult(NSArray *x, NSArray *y) {
    return [x[0] compare:y[0]];
  }];
  return nil;
}
- (void)frameDuration:(CMTime *)frameDuration {
  *frameDuration = CMTimeMake(1, 30);
}
- (void)startTimeForEffect:(CMTime *)startTime {
  *startTime = kCMTimeZero;
}
- (void)durationTimeForEffect:(CMTime *)duration {
  *duration = CMTimeMake(10, 1);
}
- (NSError *)removeKeyframeAtIndex:(NSUInteger)index fromParameter:(NSUInteger)parameterID andChannel:(NSUInteger)channel {
  self.keyframeCalls++;
  NSMutableArray<NSMutableArray *> *keys = [self keysOf:parameterID];
  if (index >= keys.count) return [NSError errorWithDomain:@"InspectorHost" code:1 userInfo:nil];
  [keys removeObjectAtIndex:index];
  return nil;
}
- (NSError *)setParameter:(UInt32)parameterID name:(NSString *)name {
  if (!self.names) self.names = [NSMutableDictionary dictionary];
  self.names[@(parameterID)] = name;
  return nil;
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
