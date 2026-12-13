/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLookJSON.h"

BOOL TextColourFromHex(id hex, TextColour *colour) {
  if (![hex isKindOfClass:NSString.class]) return NO;
  NSString *digits = [hex hasPrefix:@"#"] ? [hex substringFromIndex:1] : hex;
  if (digits.length != 6 && digits.length != 8) return NO;
  unsigned long long value = 0;
  NSScanner *scanner = [NSScanner scannerWithString:digits];
  if (![scanner scanHexLongLong:&value] || !scanner.isAtEnd) return NO;
  if (digits.length == 6) value = value << 8 | 0xff;
  *colour = (TextColour){(value >> 24 & 0xff) / 255.0, (value >> 16 & 0xff) / 255.0, (value >> 8 & 0xff) / 255.0,
                         (value & 0xff) / 255.0};
  return YES;
}

static unsigned TextByte(CGFloat component) {
  return (unsigned)lround(MIN(MAX(component, 0), 1) * 255);
}

NSString *TextHexFromColour(TextColour colour) {
  return [NSString stringWithFormat:@"#%02x%02x%02x%02x", TextByte(colour.red), TextByte(colour.green),
                                    TextByte(colour.blue), TextByte(colour.alpha)];
}

NSArray<NSString *> *TextArrangementNames(void) {
  return @[ @"lines", @"stack", @"staircase" ];
}

NSArray<NSString *> *TextMotionBlurNames(void) {
  return @[ @"blend", @"smear", @"off" ];
}

static TextAccent *TextAccentFromJSON(id object) {
  if (![object isKindOfClass:NSDictionary.class]) return nil;
  NSString *font = [object[@"font"] isKindOfClass:NSString.class] ? object[@"font"] : @"InstrumentSerif-Italic";
  id scale = object[@"scale"];
  TextColour colour = {1, 1, 1, 1};
  BOOL coloured = TextColourFromHex(object[@"color"], &colour);
  CGFloat size = [scale isKindOfClass:NSNumber.class] && isfinite([scale doubleValue]) ? [scale doubleValue] : 1.2;
  return [[TextAccent alloc] initWithFontName:font scale:MIN(MAX(size, 0.25), 4) coloured:coloured colour:colour];
}

static TextWords *TextWordsFromJSON(id object) {
  if (![object isKindOfClass:NSDictionary.class]) return [TextWords none];
  TextColour colour = {1, 1, 1, 1};
  BOOL coloured = TextColourFromHex(object[@"color"], &colour);
  id visible = object[@"visible"];
  NSInteger count = [visible isKindOfClass:NSNumber.class] ? [visible integerValue] : 0;
  return [[TextWords alloc] initWithReveal:[object[@"reveal"] isKindOfClass:NSNumber.class] && [object[@"reveal"] boolValue]
                                   visible:(NSUInteger)MAX(count, 0)
                                  coloured:coloured
                                    colour:colour];
}

@implementation TextLook (JSON)

+ (instancetype)lookWithJSONObject:(id)object {
  NSDictionary *json = [object isKindOfClass:NSDictionary.class] ? object : nil;
  if (!json) return [self plain];
  NSArray *layersJSON = json[@"layers"];
  NSMutableArray<TextLayer *> *layers = [NSMutableArray array];
  if ([layersJSON isKindOfClass:NSArray.class])
    for (id layerJSON in layersJSON) {
      TextLayer *layer = [TextLayer layerWithJSONObject:layerJSON];
      if (layer) [layers addObject:layer];
    }
  else
    [layers addObject:[TextLayer layerWithShader:@"face"]];
  BOOL allCaps = [json[@"allCaps"] isKindOfClass:NSNumber.class] && [json[@"allCaps"] boolValue];
  NSUInteger arrangement = [TextArrangementNames() indexOfObject:json[@"arrangement"] ?: @"lines"];
  id step = json[@"step"];
  NSUInteger blur = [TextMotionBlurNames() indexOfObject:json[@"motionBlur"] ?: @"blend"];
  return [[self alloc] initWithAllCaps:allCaps
                                accent:TextAccentFromJSON(json[@"accent"])
                           arrangement:arrangement == NSNotFound ? TextArrangementLines : (TextArrangement)arrangement
                                  step:[step isKindOfClass:NSNumber.class] ? MIN(MAX([step doubleValue], 0), 4) : 1
                                 words:TextWordsFromJSON(json[@"words"])
                                layers:layers
                                motion:[TextMotion motionWithJSONObject:json[@"motion"]]
                            motionBlur:blur == NSNotFound ? TextMotionBlurBlend : (TextMotionBlur)blur];
}

+ (instancetype)lookWithJSONString:(NSString *)string {
  NSData *data = [string dataUsingEncoding:NSUTF8StringEncoding];
  id object = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
  return [self lookWithJSONObject:object];
}

- (NSDictionary<NSString *, id> *)JSONObject {
  NSMutableArray *layers = [NSMutableArray array];
  for (TextLayer *layer in self.layers) [layers addObject:layer.JSONObject];
  NSMutableDictionary *json = [@{
    @"allCaps" : @(self.allCaps),
    @"arrangement" : TextArrangementNames()[self.arrangement],
    @"step" : @(self.step),
    @"layers" : layers,
    @"motion" : self.motion.JSONObject
  } mutableCopy];
  TextAccent *accent = self.accent;
  if (accent) {
    NSMutableDictionary *accentJSON = [@{@"font" : accent.fontName, @"scale" : @(accent.scale)} mutableCopy];
    if (accent.coloured) accentJSON[@"color"] = TextHexFromColour(accent.colour);
    json[@"accent"] = accentJSON;
  }
  if (self.motionBlur != TextMotionBlurBlend) json[@"motionBlur"] = TextMotionBlurNames()[self.motionBlur];
  TextWords *words = self.words;
  if (words.reveal || words.visible || words.coloured) {
    NSMutableDictionary *wordsJSON = [@{@"reveal" : @(words.reveal), @"visible" : @(words.visible)} mutableCopy];
    if (words.coloured) wordsJSON[@"color"] = TextHexFromColour(words.colour);
    json[@"words"] = wordsJSON;
  }
  return json;
}

- (NSString *)JSONString {
  NSData *data = [NSJSONSerialization dataWithJSONObject:self.JSONObject options:NSJSONWritingSortedKeys error:NULL];
  return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"{}";
}

@end
