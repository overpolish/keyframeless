/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextState.h"

#import "TextParameters.h"

// Alignment and Anchor arrive as numbers, also from FCPXML, so anything
// outside their three values is taken as the middle one.
static NSInteger TextChoice(double value) {
  return value >= 0 && value <= 2 ? (NSInteger)lround(value) : 1;
}

@implementation TextState

+ (instancetype)stateFromAPIManager:(id<PROAPIAccessing>)apiManager atTime:(CMTime)time {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSString *text = nil, *font = nil;
  double size = 0, width = 0, x = 0.5, y = 0.5, red = 1, green = 1, blue = 1, alpha = 1, spacing = 0, tracking = 0;
  int alignment = TextAlignmentCentre, anchor = TextAnchorMiddle;
  if (!get || ![get getStringParameterValue:&text fromParameter:TextParameterString] ||
      ![get getStringParameterValue:&font fromParameter:TextParameterFontName] ||
      ![get getFloatValue:&size fromParameter:TextParameterSize atTime:time] ||
      ![get getRedValue:&red greenValue:&green blueValue:&blue alphaValue:&alpha fromParameter:TextParameterColour
                 atTime:time] ||
      ![get getFloatValue:&spacing fromParameter:TextParameterLineSpacing atTime:time] ||
      ![get getFloatValue:&tracking fromParameter:TextParameterTracking atTime:time] ||
      ![get getIntValue:&alignment fromParameter:TextParameterAlignment atTime:time] ||
      ![get getIntValue:&anchor fromParameter:TextParameterAnchor atTime:time] ||
      ![get getFloatValue:&width fromParameter:TextParameterWidth atTime:time] ||
      ![get getXValue:&x YValue:&y fromParameter:TextParameterPosition atTime:time])
    return nil;
  TextColour colour = {red, green, blue, alpha};
  TextStyle *style = [[TextStyle alloc] initWithFontName:font ?: @""
                                                    size:size
                                                  colour:colour
                                             lineSpacing:spacing
                                                tracking:tracking];
  TextPlacement placement = {{x, y}, width, TextChoice(alignment), TextChoice(anchor)};
  return [[self alloc] initWithText:text ?: @"" style:style placement:placement];
}

// A property list keeps the state readable as fields are added, at a cost
// that is small next to drawing the text.
+ (instancetype)stateWithData:(NSData *)data {
  NSDictionary *plist = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
  if (![plist isKindOfClass:NSDictionary.class]) return nil;
  NSString *text = plist[@"text"], *font = plist[@"font"];
  NSArray<NSNumber *> *rgba = plist[@"colour"];
  if (![text isKindOfClass:NSString.class] || ![font isKindOfClass:NSString.class] ||
      ![rgba isKindOfClass:NSArray.class] || rgba.count != 4)
    return nil;
  NSArray<NSString *> *keys = @[ @"size", @"spacing", @"tracking", @"width", @"x", @"y", @"alignment", @"anchor" ];
  for (id number in [plist objectsForKeys:keys notFoundMarker:NSNull.null])
    if (![number isKindOfClass:NSNumber.class]) return nil;
  for (id component in rgba)
    if (![component isKindOfClass:NSNumber.class]) return nil;
  TextColour colour = {rgba[0].doubleValue, rgba[1].doubleValue, rgba[2].doubleValue, rgba[3].doubleValue};
  TextStyle *style = [[TextStyle alloc] initWithFontName:font
                                                    size:[plist[@"size"] doubleValue]
                                                  colour:colour
                                             lineSpacing:[plist[@"spacing"] doubleValue]
                                                tracking:[plist[@"tracking"] doubleValue]];
  TextPlacement placement = {{[plist[@"x"] doubleValue], [plist[@"y"] doubleValue]},
                             [plist[@"width"] doubleValue],
                             TextChoice([plist[@"alignment"] doubleValue]),
                             TextChoice([plist[@"anchor"] doubleValue])};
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
  TextPlacement placement = self.placement;
  NSDictionary *plist = @{
    @"text" : self.text,
    @"font" : self.style.fontName,
    @"size" : @(self.style.size),
    @"spacing" : @(self.style.lineSpacing),
    @"tracking" : @(self.style.tracking),
    @"colour" : @[ @(colour.red), @(colour.green), @(colour.blue), @(colour.alpha) ],
    @"width" : @(placement.width),
    @"x" : @(placement.position.x),
    @"y" : @(placement.position.y),
    @"alignment" : @(placement.alignment),
    @"anchor" : @(placement.anchor),
  };
  return [NSPropertyListSerialization dataWithPropertyList:plist
                                                    format:NSPropertyListBinaryFormat_v1_0
                                                   options:0
                                                     error:NULL];
}

@end
