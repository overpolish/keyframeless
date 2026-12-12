/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayer.h"

#import "TextLookJSON.h"

// The furthest any length in a layer reaches, in ems: past this a layer is
// broken rather than styled.
static const CGFloat TextLayerLengthLimit = 4;

NSArray<NSString *> *TextLayerKindNames(void) {
  return @[ @"face", @"outline", @"shadow", @"glow", @"background", @"pill", @"underline", @"wordGlow" ];
}

NSArray<NSString *> *TextLayerKindTitles(void) {
  return @[ @"Face", @"Outline", @"Shadow", @"Glow", @"Background", @"Pill", @"Underline", @"Word Glow" ];
}

static CGFloat TextLayerNumber(NSDictionary *json, NSString *key, CGFloat low, CGFloat high, CGFloat fallback) {
  id value = json[key];
  if (![value isKindOfClass:NSNumber.class] || !isfinite([value doubleValue])) return fallback;
  return MIN(MAX([value doubleValue], low), high);
}

@implementation TextLayer

+ (instancetype)layerOfKind:(TextLayerKind)kind {
  TextLayer *layer = [[self alloc] init];
  layer.kind = kind;
  layer.colour = (TextColour){0, 0, 0, 1};
  layer.width = 0.05;
  layer.angle = 180;
  layer.distance = 0.1;
  layer.softness = 0.15;
  layer.radius = kind == TextLayerBackground ? 0.1 : kind == TextLayerPill ? 0.25 : 0.3;
  layer.padding = kind == TextLayerPill ? 0.12 : 0.2;
  layer.shape = TextBackgroundBlock;
  if (kind == TextLayerShadow) layer.colour = (TextColour){0, 0, 0, 0.4};
  if (kind == TextLayerGlow || kind == TextLayerFace) layer.colour = (TextColour){1, 1, 1, 1};
  if (kind == TextLayerBackground) layer.colour = (TextColour){0, 0, 0, 0.62};
  // Marks on the said word default to the highlight yellow Screenwide uses,
  // with Screenwide's underline geometry.
  if (kind == TextLayerPill || kind == TextLayerUnderline || kind == TextLayerWordGlow)
    layer.colour = (TextColour){1, 0.839, 0.039, 1};
  if (kind == TextLayerUnderline) {
    layer.width = 0.08;
    layer.distance = 0.17;
  }
  return layer;
}

+ (instancetype)layerWithJSONObject:(id)object {
  if (![object isKindOfClass:NSDictionary.class]) return nil;
  NSUInteger kind = [TextLayerKindNames() indexOfObject:object[@"kind"] ?: @""];
  if (kind == NSNotFound) return nil;
  TextLayer *layer = [self layerOfKind:(TextLayerKind)kind];
  TextColour colour = layer.colour;
  if (TextColourFromHex(object[@"color"], &colour)) layer.colour = colour;
  layer.width = TextLayerNumber(object, @"width", 0, TextLayerLengthLimit, layer.width);
  layer.angle = TextLayerNumber(object, @"angle", -360, 360, layer.angle);
  layer.distance = TextLayerNumber(object, @"distance", 0, TextLayerLengthLimit, layer.distance);
  layer.softness = TextLayerNumber(object, @"softness", 0, TextLayerLengthLimit, layer.softness);
  layer.radius = TextLayerNumber(object, @"radius", 0, TextLayerLengthLimit, layer.radius);
  layer.padding = TextLayerNumber(object, @"padding", 0, TextLayerLengthLimit, layer.padding);
  layer.shape = [object[@"shape"] isEqual:@"lines"] ? TextBackgroundLines : TextBackgroundBlock;
  return layer;
}

- (id)copyWithZone:(NSZone *)zone {
  TextLayer *copy = [[TextLayer allocWithZone:zone] init];
  copy.kind = self.kind;
  copy.colour = self.colour;
  copy.width = self.width;
  copy.angle = self.angle;
  copy.distance = self.distance;
  copy.softness = self.softness;
  copy.radius = self.radius;
  copy.shape = self.shape;
  copy.padding = self.padding;
  return copy;
}

- (NSDictionary<NSString *, id> *)JSONObject {
  NSString *kind = TextLayerKindNames()[self.kind], *colour = TextHexFromColour(self.colour);
  switch (self.kind) {
  case TextLayerFace:
    return @{@"kind" : kind};
  case TextLayerOutline:
    return @{@"kind" : kind, @"color" : colour, @"width" : @(self.width)};
  case TextLayerShadow:
    return @{
      @"kind" : kind,
      @"color" : colour,
      @"angle" : @(self.angle),
      @"distance" : @(self.distance),
      @"softness" : @(self.softness)
    };
  case TextLayerGlow:
  case TextLayerWordGlow:
    return @{@"kind" : kind, @"color" : colour, @"radius" : @(self.radius)};
  case TextLayerPill:
    return @{@"kind" : kind, @"color" : colour, @"padding" : @(self.padding), @"radius" : @(self.radius)};
  case TextLayerUnderline:
    return @{@"kind" : kind, @"color" : colour, @"width" : @(self.width), @"distance" : @(self.distance)};
  case TextLayerBackground:
    return @{
      @"kind" : kind,
      @"shape" : self.shape == TextBackgroundLines ? @"lines" : @"block",
      @"color" : colour,
      @"padding" : @(self.padding),
      @"radius" : @(self.radius)
    };
  }
  return @{@"kind" : kind};
}

// A shadow's softness and a glow's radius are the full spread of their
// blurred edges, so neither reaches past them.
- (CGFloat)reachWithOutline:(CGFloat)outline {
  switch (self.kind) {
  case TextLayerFace:
    return 0;
  case TextLayerOutline:
    return self.width;
  case TextLayerShadow:
    return outline + self.distance + self.softness;
  case TextLayerGlow:
  case TextLayerWordGlow:
    return outline + self.radius;
  case TextLayerBackground:
  case TextLayerPill:
    return self.padding;
  case TextLayerUnderline:
    return self.distance + self.width / 2;
  }
  return 0;
}

@end
