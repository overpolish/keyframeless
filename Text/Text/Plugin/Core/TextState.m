/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextState.h"

#import "TextArrangement.h"
#import "TextLookJSON.h"
#import "TextParameters.h"
#import "TextSaidWordValue.h"
#import "TextStyleSlots.h"

// Alignment and Anchor arrive as numbers, also from FCPXML, so anything
// outside their three values is taken as the middle one.
static NSInteger TextChoice(double value) {
  return value >= 0 && value <= 2 ? (NSInteger)lround(value) : 1;
}

// Render time and the effect's start share the input's clock in FCP
// (docs/host/time.md), so their difference is the time into the clip. The
// host hands back invalid times while a clip is still being placed.
TextTiming TextTimingInClip(double elapsed, double length, double frame, TextMotionPlay play) {
  if (!isfinite(elapsed) || !isfinite(length) || length <= 0) return TextTimingStill;
  if (frame > 0 && frame < length) length -= frame;
  return (TextTiming){elapsed, length, play, frame > 0 && frame < length ? frame : 0};
}

static TextTiming TextTimingAt(id<PROAPIAccessing> apiManager, CMTime time, TextMotionPlay play) {
  id<FxTimingAPI_v4> timing = [apiManager apiForProtocol:@protocol(FxTimingAPI_v4)];
  if (!timing) return TextTimingStill;
  CMTime start = kCMTimeInvalid, duration = kCMTimeInvalid, frame = kCMTimeInvalid;
  [timing startTimeForEffect:&start];
  [timing durationTimeForEffect:&duration];
  [timing frameDuration:&frame];
  double frameSeconds = CMTIME_IS_VALID(frame) ? CMTimeGetSeconds(frame) : 0;
  return TextTimingInClip(CMTimeGetSeconds(CMTimeSubtract(time, start)), CMTimeGetSeconds(duration),
                          isfinite(frameSeconds) ? frameSeconds : 0, play);
}

// Said Word is read at the frame's own time, where keyframes set in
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
    NSObject<NSSecureCoding, NSCopying> *value = nil;
    [get getCustomParameterValue:&value fromParameter:TextParameterSaidWord atTime:CMTimeMakeWithSeconds(first + seconds, scale)];
    return [value isKindOfClass:TextSaidWordValue.class] ? (double)((TextSaidWordValue *)value).word : 0;
  }, CMTimeGetSeconds(duration), CMTimeGetSeconds(time) - first, count, look.words.visible);
}

@implementation TextState

+ (instancetype)stateFromAPIManager:(id<PROAPIAccessing>)apiManager atTime:(CMTime)time {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSString *text = nil, *font = nil, *look = nil;
  double size = 0, width = 0, x = 0.5, y = 0.5, red = 1, green = 1, blue = 1, alpha = 1, spacing = 0, tracking = 0;
  int alignment = TextAlignmentCentre, anchor = TextAnchorMiddle;
  BOOL animateIn = YES, animateOut = YES, wordByWord = NO;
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
  // Listed first, as Text's own easing works from the slots' keyframes.
  KFSlotsRecordKeyframes(apiManager);
  TextColour colour = {red, green, blue, alpha};
  TextStyle *style = [[TextStyle alloc] initWithFontName:font ?: @""
                                                    size:TextStyleSlotsSize(apiManager, time, size)
                                                  colour:colour
                                             lineSpacing:spacing
                                                tracking:tracking];
  TextPlacement placement = {{x, y}, width, TextChoice(alignment), TextChoice(anchor)};
  TextLook *parsedLook = [TextLook lookWithJSONString:look];
  // A clip whose host cannot read Word by Word keeps the look's own choice.
  if ([get getBoolValue:&wordByWord fromParameter:TextParameterWordByWord atTime:time])
    parsedLook = [parsedLook lookRevealingWords:wordByWord];
  TextStyleSlotsApply(apiManager, time, parsedLook);
  return [[self alloc] initWithText:text ?: @""
                              style:style
                          placement:placement
                               look:parsedLook
                             timing:TextTimingAt(apiManager, time, (TextMotionPlay){animateIn, animateOut})
                          wordTimes:TextWordTimesFrom(apiManager, time, [TextMarkup markupWithString:text ?: @""].wordCount, parsedLook)];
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
  // State written before exposures were kept reads as a sharp frame.
  NSNumber *exposure = [plist[@"exposure"] isKindOfClass:NSNumber.class] ? plist[@"exposure"] : @0;
  TextTiming timing = {[plist[@"elapsed"] doubleValue],
                       [plist[@"duration"] doubleValue],
                       {[plist[@"animateIn"] boolValue], [plist[@"animateOut"] boolValue]},
                       exposure.doubleValue};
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

// Laying text out takes Core Text a good part of a frame's work, and a title's
// layout stays the same from frame to frame while only its motion changes,
// so layouts are kept by everything they are made from.
static NSCache<NSString *, TextLayout *> *TextLayoutsKept(void) {
  static NSCache *kept;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    kept = [[NSCache alloc] init];
    kept.countLimit = 256;
  });
  return kept;
}

- (TextLayout *)layoutForFrame:(CGSize)frame {
  TextAccent *accent = self.look.accent;
  NSArray<NSValue *> *ranges = accent ? self.markup.accentRanges : @[];
  CGFloat step = self.look.arrangement == TextArrangementStaircase ? self.look.step : 0;
  TextStyle *style = self.style;
  TextPlacement placement = self.placement;
  NSString *key = [NSString stringWithFormat:@"%@\x1f%@\x1f%@ %g\x1f%@ %g %g %g\x1f%g %g %g %d %d\x1f%g\x1f%g %g",
                                             self.displayText, [ranges componentsJoinedByString:@","], accent.fontName ?: @"",
                                             accent.scale, style.fontName, style.size, style.lineSpacing, style.tracking,
                                             placement.position.x, placement.position.y, placement.width,
                                             (int)placement.alignment, (int)placement.anchor, step, frame.width, frame.height];
  TextLayout *layout = [TextLayoutsKept() objectForKey:key];
  if (layout) return layout;
  TextAccentSpans *spans = ranges.count ? [[TextAccentSpans alloc] initWithRanges:ranges
                                                                         fontName:accent.fontName
                                                                            scale:accent.scale]
                                        : nil;
  layout = [TextLayout layoutWithText:self.displayText style:style frame:frame placement:placement accents:spans step:step];
  if (layout) [TextLayoutsKept() setObject:layout forKey:key];
  return layout;
}

- (TextState *)stateAtElapsed:(double)elapsed {
  TextTiming timing = self.timing;
  timing.elapsed = elapsed;
  timing.exposure = 0;
  return [[TextState alloc] initWithText:self.markup.string
                                   style:self.style
                               placement:self.placement
                                    look:self.look
                                  timing:timing
                               wordTimes:self.wordTimes];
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
    @"exposure" : @(self.timing.exposure),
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

CGRect TextPaddedBox(TextState *state, TextLayout *layout) {
  CGFloat padding = state.look.boxPadding * state.style.size;
  return CGRectInset(layout.box, -padding, -padding);
}

CGRect TextReachedBox(TextState *state, TextLayout *layout) {
  CGRect bounds = TextPaddedBox(state, layout), box = layout.box;
  CGFloat em = state.style.size;
  for (TextLayer *layer in state.look.layers)
    for (SSParameter *parameter in layer.parameters)
      if (parameter.kind == SSParameterPoint) {
        simd_float4 value = [layer valueForParameter:parameter];
        CGPoint point = CGPointMake(CGRectGetMidX(box) + value.x * em, CGRectGetMidY(box) + value.y * em);
        bounds = CGRectUnion(bounds, CGRectMake(point.x, point.y, 0, 0));
      }
  return bounds;
}
