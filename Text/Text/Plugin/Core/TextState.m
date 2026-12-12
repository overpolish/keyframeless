/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextState.h"

#import "TextArrangement.h"
#import "TextLookJSON.h"
#import "TextParameters.h"

// Alignment and Anchor arrive as numbers, also from FCPXML, so anything
// outside their three values is taken as the middle one.
static NSInteger TextChoice(double value) {
  return value >= 0 && value <= 2 ? (NSInteger)lround(value) : 1;
}

// Render time and the effect's start share the input's clock in FCP
// (docs/host/time.md), so their difference is the time into the clip. The
// host hands back invalid times while a clip is still being placed.
static TextTiming TextTimingAt(id<PROAPIAccessing> apiManager, CMTime time, TextMotionPlay play) {
  id<FxTimingAPI_v4> timing = [apiManager apiForProtocol:@protocol(FxTimingAPI_v4)];
  CMTime start = kCMTimeInvalid, duration = kCMTimeInvalid;
  [timing startTimeForEffect:&start];
  [timing durationTimeForEffect:&duration];
  double elapsed = CMTimeGetSeconds(CMTimeSubtract(time, start)), length = CMTimeGetSeconds(duration);
  if (!timing || !isfinite(elapsed) || !isfinite(length) || length <= 0) return TextTimingStill;
  return (TextTiming){elapsed, length, play};
}

@implementation TextState

+ (instancetype)stateFromAPIManager:(id<PROAPIAccessing>)apiManager atTime:(CMTime)time {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSString *text = nil, *font = nil, *look = nil;
  double size = 0, width = 0, x = 0.5, y = 0.5, red = 1, green = 1, blue = 1, alpha = 1, spacing = 0, tracking = 0;
  int alignment = TextAlignmentCentre, anchor = TextAnchorMiddle;
  BOOL animateIn = YES, animateOut = YES;
  if (!get || ![get getStringParameterValue:&text fromParameter:TextParameterString] ||
      ![get getStringParameterValue:&font fromParameter:TextParameterFontName] ||
      ![get getStringParameterValue:&look fromParameter:TextParameterLook] ||
      ![get getFloatValue:&size fromParameter:TextParameterSize atTime:time] ||
      ![get getRedValue:&red greenValue:&green blueValue:&blue alphaValue:&alpha fromParameter:TextParameterColour
                 atTime:time] ||
      ![get getFloatValue:&spacing fromParameter:TextParameterLineSpacing atTime:time] ||
      ![get getFloatValue:&tracking fromParameter:TextParameterTracking atTime:time] ||
      ![get getIntValue:&alignment fromParameter:TextParameterAlignment atTime:time] ||
      ![get getIntValue:&anchor fromParameter:TextParameterAnchor atTime:time] ||
      ![get getFloatValue:&width fromParameter:TextParameterWidth atTime:time] ||
      ![get getXValue:&x YValue:&y fromParameter:TextParameterPosition atTime:time] ||
      ![get getBoolValue:&animateIn fromParameter:TextParameterAnimateIn atTime:time] ||
      ![get getBoolValue:&animateOut fromParameter:TextParameterAnimateOut atTime:time])
    return nil;
  TextColour colour = {red, green, blue, alpha};
  TextStyle *style = [[TextStyle alloc] initWithFontName:font ?: @""
                                                    size:size
                                                  colour:colour
                                             lineSpacing:spacing
                                                tracking:tracking];
  TextPlacement placement = {{x, y}, width, TextChoice(alignment), TextChoice(anchor)};
  return [[self alloc] initWithText:text ?: @""
                              style:style
                          placement:placement
                               look:[TextLook lookWithJSONString:look]
                             timing:TextTimingAt(apiManager, time, (TextMotionPlay){animateIn, animateOut})];
}

// A property list keeps the state readable as fields are added, at a cost
// that is small next to drawing the text.
+ (instancetype)stateWithData:(NSData *)data {
  NSDictionary *plist = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
  if (![plist isKindOfClass:NSDictionary.class]) return nil;
  NSString *text = plist[@"text"], *font = plist[@"font"], *look = plist[@"look"];
  NSArray<NSNumber *> *rgba = plist[@"colour"];
  if (![text isKindOfClass:NSString.class] || ![font isKindOfClass:NSString.class] ||
      ![look isKindOfClass:NSString.class] || ![rgba isKindOfClass:NSArray.class] || rgba.count != 4)
    return nil;
  NSArray<NSString *> *keys = @[
    @"size", @"spacing", @"tracking", @"width", @"x", @"y", @"alignment", @"anchor", @"elapsed", @"duration",
    @"animateIn", @"animateOut"
  ];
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
  TextTiming timing = {[plist[@"elapsed"] doubleValue],
                       [plist[@"duration"] doubleValue],
                       {[plist[@"animateIn"] boolValue], [plist[@"animateOut"] boolValue]}};
  return [[self alloc] initWithText:text
                              style:style
                          placement:placement
                               look:[TextLook lookWithJSONString:look]
                             timing:timing];
}

- (instancetype)initWithText:(NSString *)text
                       style:(TextStyle *)style
                   placement:(TextPlacement)placement
                        look:(TextLook *)look
                      timing:(TextTiming)timing {
  if ((self = [super init])) {
    _markup = [TextMarkup markupWithString:text];
    _text = _markup.plainText;
    _style = style;
    _placement = placement;
    _look = look;
    _timing = timing;
    NSString *capitals = look.allCaps ? [_text uppercaseStringWithLocale:NSLocale.currentLocale] : _text;
    NSString *shown = capitals.length == _text.length ? capitals : _text;
    _displayText = look.arrangement == TextArrangementStack ? TextStackedText(shown, _markup.accentRanges) : [shown copy];
  }
  return self;
}

- (TextLayout *)layoutForFrame:(CGSize)frame {
  TextAccent *accent = self.look.accent;
  TextAccentSpans *spans = accent && self.markup.accentRanges.count
                               ? [[TextAccentSpans alloc] initWithRanges:self.markup.accentRanges
                                                                fontName:accent.fontName
                                                                   scale:accent.scale]
                               : nil;
  CGFloat step = self.look.arrangement == TextArrangementStaircase ? self.look.step : 0;
  return [TextLayout layoutWithText:self.displayText
                              style:self.style
                              frame:frame
                          placement:self.placement
                            accents:spans
                               step:step];
}

- (NSData *)data {
  TextColour colour = self.style.colour;
  NSDictionary *plist = @{
    @"text" : self.markup.string,
    @"font" : self.style.fontName,
    @"look" : self.look.JSONString,
    @"size" : @(self.style.size),
    @"colour" : @[ @(colour.red), @(colour.green), @(colour.blue), @(colour.alpha) ],
    @"spacing" : @(self.style.lineSpacing),
    @"tracking" : @(self.style.tracking),
    @"width" : @(self.placement.width),
    @"x" : @(self.placement.position.x),
    @"y" : @(self.placement.position.y),
    @"alignment" : @(self.placement.alignment),
    @"anchor" : @(self.placement.anchor),
    @"elapsed" : @(self.timing.elapsed),
    @"duration" : @(self.timing.duration),
    @"animateIn" : @(self.timing.play.in),
    @"animateOut" : @(self.timing.play.out),
  };
  return [NSPropertyListSerialization dataWithPropertyList:plist
                                                    format:NSPropertyListBinaryFormat_v1_0
                                                   options:0
                                                     error:NULL];
}

@end
