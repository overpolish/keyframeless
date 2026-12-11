/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLookJSON.h"

// The furthest any length in a look reaches, in ems: past this a look is
// broken rather than styled.
static const CGFloat TextLookLengthLimit = 4;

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

static NSDictionary *TextObject(id object) {
  return [object isKindOfClass:NSDictionary.class] ? object : nil;
}

// A number from `object[key]` within `low...high`, or `fallback`.
static CGFloat TextNumber(NSDictionary *object, NSString *key, CGFloat low, CGFloat high, CGFloat fallback) {
  id value = object[key];
  if (![value isKindOfClass:NSNumber.class] || !isfinite([value doubleValue])) return fallback;
  return MIN(MAX([value doubleValue], low), high);
}

static TextColour TextColourIn(NSDictionary *object, TextColour fallback) {
  TextColour colour = fallback;
  return TextColourFromHex(object[@"color"], &colour) ? colour : fallback;
}

@implementation TextLook (JSON)

+ (instancetype)lookWithJSONObject:(id)object {
  TextLook *plain = [self plain];
  NSDictionary *json = TextObject(object);
  if (!json) return plain;
  NSDictionary *outlineJSON = TextObject(json[@"outline"]), *shadowJSON = TextObject(json[@"shadow"]);
  NSDictionary *glowJSON = TextObject(json[@"glow"]), *backgroundJSON = TextObject(json[@"background"]);
  TextOutlineLook outline = plain.outline;
  if (outlineJSON)
    outline = (TextOutlineLook){YES, TextColourIn(outlineJSON, outline.colour),
                                TextNumber(outlineJSON, @"width", 0, TextLookLengthLimit, 0.05)};
  TextShadowLook shadow = plain.shadow;
  if (shadowJSON)
    shadow = (TextShadowLook){YES, TextColourIn(shadowJSON, shadow.colour),
                              TextNumber(shadowJSON, @"angle", -360, 360, 180),
                              TextNumber(shadowJSON, @"distance", 0, TextLookLengthLimit, 0.1),
                              TextNumber(shadowJSON, @"softness", 0, TextLookLengthLimit, 0.15)};
  TextGlowLook glow = plain.glow;
  if (glowJSON)
    glow = (TextGlowLook){YES, TextColourIn(glowJSON, glow.colour),
                          TextNumber(glowJSON, @"radius", 0, TextLookLengthLimit, 0.3)};
  TextBackgroundLook background = plain.background;
  if (backgroundJSON)
    background = (TextBackgroundLook){YES,
                                      [backgroundJSON[@"shape"] isEqual:@"lines"] ? TextBackgroundLines
                                                                                  : TextBackgroundBlock,
                                      TextColourIn(backgroundJSON, background.colour),
                                      TextNumber(backgroundJSON, @"padding", 0, TextLookLengthLimit, 0.2),
                                      TextNumber(backgroundJSON, @"radius", 0, TextLookLengthLimit, 0.1)};
  BOOL allCaps = [json[@"allCaps"] isKindOfClass:NSNumber.class] && [json[@"allCaps"] boolValue];
  return [[self alloc] initWithAllCaps:allCaps
                               outline:outline
                                shadow:shadow
                                  glow:glow
                            background:background
                                motion:[TextMotion motionWithJSONObject:json[@"motion"]]];
}

+ (instancetype)lookWithJSONString:(NSString *)string {
  NSData *data = [string dataUsingEncoding:NSUTF8StringEncoding];
  id object = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
  return [self lookWithJSONObject:object];
}

- (NSDictionary<NSString *, id> *)JSONObject {
  NSMutableDictionary *json = [NSMutableDictionary dictionary];
  json[@"allCaps"] = @(self.allCaps);
  if (self.outline.on)
    json[@"outline"] = @{@"color" : TextHexFromColour(self.outline.colour), @"width" : @(self.outline.width)};
  if (self.shadow.on)
    json[@"shadow"] = @{
      @"color" : TextHexFromColour(self.shadow.colour),
      @"angle" : @(self.shadow.angle),
      @"distance" : @(self.shadow.distance),
      @"softness" : @(self.shadow.softness)
    };
  if (self.glow.on) json[@"glow"] = @{@"color" : TextHexFromColour(self.glow.colour), @"radius" : @(self.glow.radius)};
  if (self.background.on)
    json[@"background"] = @{
      @"shape" : self.background.shape == TextBackgroundLines ? @"lines" : @"block",
      @"color" : TextHexFromColour(self.background.colour),
      @"padding" : @(self.background.padding),
      @"radius" : @(self.background.radius)
    };
  json[@"motion"] = self.motion.JSONObject;
  return json;
}

- (NSString *)JSONString {
  NSData *data = [NSJSONSerialization dataWithJSONObject:self.JSONObject options:NSJSONWritingSortedKeys error:NULL];
  return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"{}";
}

@end
