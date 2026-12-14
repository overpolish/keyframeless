/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "InspectorHost.h"

@implementation InspectorHost
- (instancetype)init {
  if ((self = [super init])) {
    _values = [NSMutableDictionary dictionary];
    _sliderMaximums = [NSMutableDictionary dictionary];
    _flags = [NSMutableDictionary dictionary];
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
  return CMTimeMake(1, 1);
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
