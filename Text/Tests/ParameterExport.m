/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Writes the plug-in's own parameter registration as JSON, so
// scripts/motion-template.py publishes the controls in registration order
// rather than in an order picked by hand in Motion. It produces a file rather
// than checking behaviour, so it runs only when asked:
//
//   KF_TEST_SUITES=ParameterExport Text/Tests/run.sh parameters.json
#import "TextPlugin.h"

#import <stdio.h>

// The creation API with every registration Text makes, recorded in order.
@interface RecordingHost : NSObject <PROAPIAccessing>
@property(nonatomic, strong) NSMutableArray<NSDictionary *> *parameters;
@end

@implementation RecordingHost
- (instancetype)init {
  if ((self = [super init])) _parameters = [NSMutableArray array];
  return self;
}
- (id)apiForProtocol:(Protocol *)protocol {
  return protocol == @protocol(FxParameterCreationAPI_v5) ? self : nil;
}
- (BOOL)record:(UInt32)identifier name:(NSString *)name kind:(NSString *)kind flags:(FxParameterFlags)flags {
  [self.parameters addObject:@{
    @"id" : @(identifier),
    @"name" : name,
    @"kind" : kind,
    @"customUI" : @((flags & kFxParameterFlag_CUSTOM_UI) != 0),
    @"hidden" : @((flags & kFxParameterFlag_HIDDEN) != 0),
  }];
  return YES;
}
- (BOOL)addStringParameterWithName:(NSString *)name
                       parameterID:(UInt32)parameterID
                      defaultValue:(NSString *)defaultValue
                    parameterFlags:(FxParameterFlags)flags {
  return [self record:parameterID name:name kind:@"string" flags:flags];
}
- (BOOL)addCustomParameterWithName:(NSString *)name
                       parameterID:(UInt32)parameterID
                      defaultValue:(id)defaultValue
                    parameterFlags:(FxParameterFlags)flags {
  return [self record:parameterID name:name kind:@"custom" flags:flags];
}
- (BOOL)addFloatSliderWithName:(NSString *)name
                   parameterID:(UInt32)parameterID
                  defaultValue:(double)defaultValue
                  parameterMin:(double)min
                  parameterMax:(double)max
                     sliderMin:(double)sliderMin
                     sliderMax:(double)sliderMax
                         delta:(double)delta
                parameterFlags:(FxParameterFlags)flags {
  return [self record:parameterID name:name kind:@"float" flags:flags];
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
  return [self record:parameterID name:name kind:@"int" flags:flags];
}
- (BOOL)addColorParameterWithName:(NSString *)name
                      parameterID:(UInt32)parameterID
                       defaultRed:(double)red
                     defaultGreen:(double)green
                      defaultBlue:(double)blue
                     defaultAlpha:(double)alpha
                   parameterFlags:(FxParameterFlags)flags {
  return [self record:parameterID name:name kind:@"color" flags:flags];
}
- (BOOL)addPointParameterWithName:(NSString *)name
                      parameterID:(UInt32)parameterID
                         defaultX:(double)x
                         defaultY:(double)y
                   parameterFlags:(FxParameterFlags)flags {
  return [self record:parameterID name:name kind:@"point" flags:flags];
}
- (BOOL)addToggleButtonWithName:(NSString *)name
                    parameterID:(UInt32)parameterID
                   defaultValue:(BOOL)defaultValue
                 parameterFlags:(FxParameterFlags)flags {
  return [self record:parameterID name:name kind:@"bool" flags:flags];
}
@end

int main(int argc, const char *argv[]) {
  @autoreleasepool {
    if (argc != 2) {
      fprintf(stderr, "usage: ParameterExport <output.json>\n");
      return 2;
    }
    RecordingHost *host = [RecordingHost new];
    TextPlugin *plugin = [(id)[TextPlugin alloc] initWithAPIManager:host];
    NSError *error = nil;
    if (![plugin addParametersWithError:&error]) {
      fprintf(stderr, "parameter registration failed: %s\n", error.localizedDescription.UTF8String ?: "unknown error");
      return 1;
    }
    NSData *json = [NSJSONSerialization dataWithJSONObject:@{@"parameters" : host.parameters}
                                                   options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys
                                                     error:&error];
    if (!json || ![json writeToFile:@(argv[1]) options:NSDataWritingAtomic error:&error]) {
      fprintf(stderr, "could not write %s: %s\n", argv[1], error.localizedDescription.UTF8String ?: "unknown error");
      return 1;
    }
  }
  return 0;
}
