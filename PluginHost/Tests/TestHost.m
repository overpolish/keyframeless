/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TestHost.h"

@interface TestHost (Creation) <FxParameterCreationAPI_v5>
@end

@implementation TestHost

- (instancetype)init {
  if ((self = [super init])) {
    _time = CMTimeMake(1, 1);
    _registered = [NSMutableDictionary dictionary];
  }
  return self;
}

- (id)apiForProtocol:(Protocol *)protocol {
  return [self.missing containsObject:protocol] ? nil : self;
}

- (void)startAction:(id)sender {
  self.actionDepth++;
  self.actionsStarted++;
}

- (void)endAction:(id)sender {
  self.actionDepth--;
}

- (CMTime)currentTime {
  return self.time;
}

- (BOOL)startUndoGroup:(NSString *)name {
  self.undoDepth++;
  self.undoGroups++;
  self.lastUndoName = name;
  return YES;
}

- (BOOL)endUndoGroup {
  self.undoDepth--;
  return YES;
}

- (BOOL)addCustomParameterWithName:(NSString *)name
                       parameterID:(UInt32)parameterID
                      defaultValue:(id<NSSecureCoding, NSObject>)defaultValue
                    parameterFlags:(FxParameterFlags)flags {
  self.registered[@(parameterID)] = @{@"name" : name, @"default" : defaultValue, @"flags" : @(flags)};
  return YES;
}

- (BOOL)addIntSliderWithName:(NSString *)name
                 parameterID:(UInt32)parameterID
                defaultValue:(int)defaultValue
                parameterMin:(int)min
                parameterMax:(int)max
                   sliderMin:(int)sliderMin
                   sliderMax:(int)sliderMax
                       delta:(int)delta
              parameterFlags:(FxParameterFlags)flags {
  self.registered[@(parameterID)] =
      @{@"name" : name, @"default" : @(defaultValue), @"range" : @[ @(min), @(max) ], @"flags" : @(flags)};
  return YES;
}

- (BOOL)addStringParameterWithName:(NSString *)name
                       parameterID:(UInt32)parameterID
                      defaultValue:(NSString *)defaultValue
                    parameterFlags:(FxParameterFlags)flags {
  self.registered[@(parameterID)] = @{@"name" : name, @"default" : defaultValue, @"flags" : @(flags)};
  return YES;
}

@end
