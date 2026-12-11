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
  double size = 0, width = 0, x = 0.5, y = 0.5, red = 1, green = 1, blue = 1, alpha = 1;
  if (!get || ![get getStringParameterValue:&text fromParameter:TextParameterString] ||
      ![get getStringParameterValue:&font fromParameter:TextParameterFontName] ||
      ![get getFloatValue:&size fromParameter:TextParameterSize atTime:time] ||
      ![get getRedValue:&red greenValue:&green blueValue:&blue alphaValue:&alpha fromParameter:TextParameterColour
                 atTime:time] ||
      ![get getFloatValue:&width fromParameter:TextParameterWidth atTime:time] ||
      ![get getXValue:&x YValue:&y fromParameter:TextParameterPosition atTime:time])
    return nil;
  TextColour colour = {red, green, blue, alpha};
  TextStyle *style = [[TextStyle alloc] initWithFontName:font ?: @"" size:size colour:colour];
  return [[self alloc] initWithText:text ?: @"" style:style placement:(TextPlacement){{x, y}, width}];
}

// A property list keeps the state readable as fields are added, at a cost
// that is small next to drawing the text.
+ (instancetype)stateWithData:(NSData *)data {
  NSDictionary *plist = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
  if (![plist isKindOfClass:NSDictionary.class]) return nil;
  NSString *text = plist[@"text"], *font = plist[@"font"];
  NSNumber *size = plist[@"size"], *width = plist[@"width"], *x = plist[@"x"], *y = plist[@"y"];
  NSArray<NSNumber *> *rgba = plist[@"colour"];
  if (![text isKindOfClass:NSString.class] || ![font isKindOfClass:NSString.class] ||
      ![rgba isKindOfClass:NSArray.class] || rgba.count != 4)
    return nil;
  for (id number in @[ size ?: NSNull.null, width ?: NSNull.null, x ?: NSNull.null, y ?: NSNull.null ])
    if (![number isKindOfClass:NSNumber.class]) return nil;
  for (id component in rgba)
    if (![component isKindOfClass:NSNumber.class]) return nil;
  TextColour colour = {rgba[0].doubleValue, rgba[1].doubleValue, rgba[2].doubleValue, rgba[3].doubleValue};
  TextStyle *style = [[TextStyle alloc] initWithFontName:font size:size.doubleValue colour:colour];
  TextPlacement placement = {{x.doubleValue, y.doubleValue}, width.doubleValue};
  return [[self alloc] initWithText:text style:style placement:placement];
}

- (instancetype)initWithText:(NSString *)text style:(TextStyle *)style placement:(TextPlacement)placement {
  if ((self = [super init])) {
    _text = [text copy];
    _style = style;
    _placement = placement;
  }
  return self;
}

- (NSData *)data {
  TextColour colour = self.style.colour;
  NSDictionary *plist = @{
    @"text" : self.text,
    @"font" : self.style.fontName,
    @"size" : @(self.style.size),
    @"colour" : @[ @(colour.red), @(colour.green), @(colour.blue), @(colour.alpha) ],
    @"width" : @(self.placement.width),
    @"x" : @(self.placement.position.x),
    @"y" : @(self.placement.position.y),
  };
  return [NSPropertyListSerialization dataWithPropertyList:plist
                                                    format:NSPropertyListBinaryFormat_v1_0
                                                   options:0
                                                     error:NULL];
}

@end
