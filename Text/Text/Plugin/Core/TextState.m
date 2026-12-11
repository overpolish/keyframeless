/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextState.h"

#import "TextParameters.h"

@implementation TextState

+ (instancetype)stateFromAPIManager:(id<PROAPIAccessing>)apiManager atTime:(CMTime)time {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSString *text = nil, *font = nil;
  double size = 0, x = 0.5, y = 0.5;
  if (!get || ![get getStringParameterValue:&text fromParameter:TextParameterString] ||
      ![get getFontName:&font fromParameter:TextParameterFont atTime:time] ||
      ![get getFloatValue:&size fromParameter:TextParameterSize atTime:time] ||
      ![get getXValue:&x YValue:&y fromParameter:TextParameterPosition atTime:time])
    return nil;
  TextStyle *style = [[TextStyle alloc] initWithFontName:font ?: @"" size:size];
  return [[self alloc] initWithText:text ?: @"" style:style position:CGPointMake(x, y)];
}

// A property list keeps the state readable as fields are added, at a cost
// that is small next to drawing the text.
+ (instancetype)stateWithData:(NSData *)data {
  NSDictionary *plist = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
  if (![plist isKindOfClass:NSDictionary.class]) return nil;
  NSString *text = plist[@"text"], *font = plist[@"font"];
  NSNumber *size = plist[@"size"], *x = plist[@"x"], *y = plist[@"y"];
  if (![text isKindOfClass:NSString.class] || ![font isKindOfClass:NSString.class] ||
      ![size isKindOfClass:NSNumber.class] || ![x isKindOfClass:NSNumber.class] || ![y isKindOfClass:NSNumber.class])
    return nil;
  TextStyle *style = [[TextStyle alloc] initWithFontName:font size:size.doubleValue];
  return [[self alloc] initWithText:text style:style position:CGPointMake(x.doubleValue, y.doubleValue)];
}

- (instancetype)initWithText:(NSString *)text style:(TextStyle *)style position:(CGPoint)position {
  if ((self = [super init])) {
    _text = [text copy];
    _style = style;
    _position = position;
  }
  return self;
}

- (NSData *)data {
  NSDictionary *plist = @{
    @"text" : self.text,
    @"font" : self.style.fontName,
    @"size" : @(self.style.size),
    @"x" : @(self.position.x),
    @"y" : @(self.position.y),
  };
  return [NSPropertyListSerialization dataWithPropertyList:plist
                                                    format:NSPropertyListBinaryFormat_v1_0
                                                   options:0
                                                     error:NULL];
}

@end
