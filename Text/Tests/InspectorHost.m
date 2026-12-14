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
- (NSMutableArray<NSMutableArray<NSNumber *> *> *)keysOf:(NSUInteger)parameterID {
  return self.keyframes[@(parameterID)];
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
- (BOOL)getCustomParameterValue:(NSObject<NSSecureCoding, NSCopying> **)value
                  fromParameter:(UInt32)parameterID
                         atTime:(CMTime)time {
  NSArray<NSMutableArray<NSNumber *> *> *keys = [self keysOf:parameterID];
  NSNumber *word = self.values[@(parameterID)];
  if (keys.count) {
    word = keys.firstObject[1];
    for (NSArray<NSNumber *> *key in keys)
      if (key[0].doubleValue <= CMTimeGetSeconds(time) + 1e-6) word = key[1];
  }
  if (!word) return NO;
  *value = [TextSaidWordValue valueWithWord:word.intValue];
  return YES;
}
- (BOOL)setCustomParameterValue:(NSObject<NSSecureCoding, NSCopying> *)value
                    toParameter:(UInt32)parameterID
                         atTime:(CMTime)time {
  if (![value isKindOfClass:TextSaidWordValue.class]) return NO;
  NSNumber *word = @(((TextSaidWordValue *)value).word);
  NSMutableArray<NSMutableArray<NSNumber *> *> *keys = [self keysOf:parameterID];
  if (!keys.count) return [self write:word to:parameterID];
  self.writes++;
  self.depthAtWrite = self.actionDepth;
  self.undoDepthAtWrite = self.undoDepth;
  if (self.refuseWrites) return NO;
  double seconds = CMTimeGetSeconds(time);
  for (NSMutableArray<NSNumber *> *key in keys)
    if (fabs(key[0].doubleValue - seconds) < 1e-6) {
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
