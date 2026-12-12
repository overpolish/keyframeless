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

// The Word parameter's keyframes as word timings: each keyframe's time into
// the clip and the parameter's value there. Only times and values are read,
// so any interpolation FCPXML gives the keyframes works.
// How many words the clip's text has, as the layout finds them.
static NSUInteger TextWordCount(NSString *markup) {
  NSString *text = [TextMarkup markupWithString:markup].plainText;
  __block NSUInteger count = 0;
  [text enumerateSubstringsInRange:NSMakeRange(0, text.length)
                           options:NSStringEnumerationByWords | NSStringEnumerationSubstringNotRequired
                        usingBlock:^(NSString *__unused word, NSRange __unused range, NSRange __unused enclosing, BOOL *__unused stop) {
                          ++count;
                        }];
  return count;
}

// The Word parameter is read at the frame's own time, where keyframes set in
// Final Cut Pro sit. FCPXML that writes them scales its times to the title's
// timeline, which FCP stretches over the clip (docs/host/parameters.md); a
// reading past the clip's end would only find the value there.
static TextWordTimes *TextWordTimesFrom(id<PROAPIAccessing> apiManager, CMTime time, NSUInteger count, TextLook *look) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  id<FxTimingAPI_v4> timing = [apiManager apiForProtocol:@protocol(FxTimingAPI_v4)];
  CMTime start = kCMTimeInvalid, duration = kCMTimeInvalid;
  [timing startTimeForEffect:&start];
  [timing durationTimeForEffect:&duration];
  if (!get || !CMTIME_IS_VALID(start) || !CMTIME_IS_VALID(duration)) return nil;
  CMTimeScale scale = time.timescale ?: 60000;
  double first = CMTimeGetSeconds(start);
  return TextWordTimesCounted(^double(double seconds) {
    double value = 0;
    [get getFloatValue:&value fromParameter:TextParameterWord atTime:CMTimeMakeWithSeconds(first + seconds, scale)];
    return value;
  }, CMTimeGetSeconds(duration), CMTimeGetSeconds(time) - first, count, look.words.visible);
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
  TextLook *parsedLook = [TextLook lookWithJSONString:look];
  return [[self alloc] initWithText:text ?: @""
                              style:style
                          placement:placement
                               look:parsedLook
                             timing:TextTimingAt(apiManager, time, (TextMotionPlay){animateIn, animateOut})
                          wordTimes:TextWordTimesFrom(apiManager, time, TextWordCount(text ?: @""), parsedLook)];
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
  NSArray *seconds = plist[@"wordSeconds"], *words = plist[@"words"];
  TextWordTimes *wordTimes = [seconds isKindOfClass:NSArray.class] && [words isKindOfClass:NSArray.class]
                                 ? [TextWordTimes timesWithSeconds:seconds words:words]
                                 : nil;
  return [[self alloc] initWithText:text
                              style:style
                          placement:placement
                               look:[TextLook lookWithJSONString:look]
                             timing:timing
                          wordTimes:wordTimes];
}

- (instancetype)initWithText:(NSString *)text
                       style:(TextStyle *)style
                   placement:(TextPlacement)placement
                        look:(TextLook *)look
                      timing:(TextTiming)timing {
  return [self initWithText:text style:style placement:placement look:look timing:timing wordTimes:nil];
}

- (instancetype)initWithText:(NSString *)text
                       style:(TextStyle *)style
                   placement:(TextPlacement)placement
                        look:(TextLook *)look
                      timing:(TextTiming)timing
                   wordTimes:(TextWordTimes *)wordTimes {
  if ((self = [super init])) {
    _wordTimes = wordTimes;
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
  NSMutableDictionary *plist = [@{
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
  } mutableCopy];
  if (self.wordTimes) {
    plist[@"wordSeconds"] = self.wordTimes.seconds;
    plist[@"words"] = self.wordTimes.words;
  }
  return [NSPropertyListSerialization dataWithPropertyList:plist
                                                    format:NSPropertyListBinaryFormat_v1_0
                                                   options:0
                                                     error:NULL];
}

@end
