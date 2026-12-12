/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayers.h"

#import "TextRaster.h"

// How a glow's radius divides: grown solid for the first part, so the type
// reads as lit, then blurred out over the rest.
static const CGFloat TextGlowSolidShare = 0.3;

CGRect TextMarkedRegion(TextScene *scene, CGSize frame, CGRect image, CGRect limit) {
  if (!scene || frame.width <= 0 || frame.height <= 0) return CGRectNull;
  CGRect bounds = scene.bounds;
  if (CGRectIsInfinite(bounds)) return limit;
  CGAffineTransform toPixels = CGAffineTransformMakeTranslation(CGRectGetMinX(image), CGRectGetMinY(image));
  toPixels = CGAffineTransformScale(toPixels, CGRectGetWidth(image) / frame.width, CGRectGetHeight(image) / frame.height);
  CGRect region = CGRectIntersection(CGRectIntegral(CGRectApplyAffineTransform(bounds, toPixels)), limit);
  return CGRectIsEmpty(region) ? CGRectNull : region;
}

// Type that reads on `colour`: black on a light one, white on a dark one, as
// Screenwide sets a word on its pill.
static TextColour TextInkOn(TextColour colour) {
  BOOL light = 0.2126 * colour.red + 0.7152 * colour.green + 0.0722 * colour.blue > 0.5;
  return light ? (TextColour){0, 0, 0, 1} : (TextColour){1, 1, 1, 1};
}

// The said word's own colour: the look's, or failing that type that reads on
// the frontmost pill. NO when the said word keeps the face's colours.
static BOOL TextSaidColour(TextLook *look, TextColour *colour) {
  if (look.words.coloured) {
    *colour = look.words.colour;
    return YES;
  }
  for (TextLayer *layer in look.layers.reverseObjectEnumerator)
    if (layer.kind == TextLayerPill) {
      *colour = TextInkOn(layer.colour);
      return YES;
    }
  return NO;
}

static simd_float4 TextSIMDColour(TextColour colour) {
  return (simd_float4){(float)colour.red, (float)colour.green, (float)colour.blue, (float)colour.alpha};
}

@implementation TextLayers {
  NSMutableArray<NSMutableData *> *_buffers;
  NSMutableData *_layers;
}

- (instancetype)init {
  if ((self = [super init])) {
    _buffers = [NSMutableArray array];
    _layers = [NSMutableData data];
  }
  return self;
}

- (NSUInteger)count {
  return _layers.length / sizeof(RSMaskLayer);
}

- (const RSMaskLayer *)layers {
  return _layers.bytes;
}

// Paints `paint` over `region` grown by `blur` pixels, blurs it, and keeps
// the region's part.
- (void)addPaint:(TextPaint)paint
           layer:(TextLayer *)layer
          colour:(TextColour)colour
            blur:(CGFloat)blur
           scene:(TextScene *)scene
           frame:(CGSize)frame
           image:(CGRect)image
          region:(CGRect)region {
  if (colour.alpha <= 0) return;
  CGFloat margin = (CGFloat)TextBlurReach(blur);
  CGRect painted = CGRectInset(region, -margin, -margin);
  size_t width = (size_t)CGRectGetWidth(painted), height = (size_t)CGRectGetHeight(painted);
  NSMutableData *buffer = [NSMutableData dataWithLength:width * height];
  if (!TextRasterize(scene, paint, layer, frame, image, painted, buffer.mutableBytes, width)) return;
  if (margin > 0) TextBlurMask(buffer.mutableBytes, width, height, width, blur);
  [_buffers addObject:buffer];
  size_t offset = (size_t)margin * width + (size_t)margin;
  RSMaskLayer mask = {{(const uint8_t *)buffer.bytes + offset, (NSUInteger)CGRectGetWidth(region),
                       (NSUInteger)CGRectGetHeight(region), width},
                      {0, 0},
                      TextSIMDColour(colour)};
  [_layers appendBytes:&mask length:sizeof(mask)];
}

// Each layer of the look becomes one mask, in the stack's order.
+ (instancetype)layersForScene:(TextScene *)scene frame:(CGSize)frame image:(CGRect)image region:(CGRect)region {
  TextLayers *layers = [[self alloc] init];
  if (!scene || CGRectIsNull(region) || CGRectIsEmpty(region) || frame.width <= 0) return layers;
  CGFloat em = scene.em, pixels = CGRectGetWidth(image) / frame.width;
  for (TextLayer *layer in scene.state.look.layers) {
    TextPaint paint = {TextPaintFace, 0, CGPointZero, TextGlyphsAll, TextWordPickAll};
    TextColour colour = layer.colour;
    CGFloat blur = 0;
    switch (layer.kind) {
    case TextLayerFace: {
      // An accent with a colour of its own paints its words as a second
      // mask over the rest, and a said word with its own colour a third.
      TextAccent *accent = scene.state.look.accent;
      TextColour said = colour;
      BOOL saidApart = scene.said.word != NSNotFound && TextSaidColour(scene.state.look, &said);
      paint.words = saidApart ? TextWordPickUnsaid : TextWordPickAll;
      colour = scene.state.style.colour;
      if (accent.coloured && scene.state.markup.accentRanges.count) {
        paint.glyphs = TextGlyphsPlain;
        [layers addPaint:paint layer:layer colour:colour blur:0 scene:scene frame:frame image:image region:region];
        paint.glyphs = TextGlyphsAccented;
        colour = accent.colour;
      }
      if (saidApart) {
        [layers addPaint:paint layer:layer colour:colour blur:0 scene:scene frame:frame image:image region:region];
        paint = (TextPaint){TextPaintFace, 0, CGPointZero, TextGlyphsAll, TextWordPickSaid};
        colour = said;
      }
      break;
    }
    case TextLayerOutline:
      if (layer.width <= 0) continue;
      paint.kind = TextPaintOutline;
      break;
    case TextLayerShadow: {
      CGFloat angle = layer.angle * M_PI / 180, distance = layer.distance * em;
      paint = (TextPaint){TextPaintSilhouette, 0, CGPointMake(sin(angle) * distance, cos(angle) * distance),
                          TextGlyphsAll, TextWordPickAll};
      blur = layer.softness * em * pixels;
      break;
    }
    case TextLayerGlow:
      paint = (TextPaint){TextPaintSilhouette, layer.radius * em * TextGlowSolidShare, CGPointZero, TextGlyphsAll, TextWordPickAll};
      blur = layer.radius * em * (1 - TextGlowSolidShare) * pixels;
      break;
    case TextLayerBackground:
      paint.kind = TextPaintBackground;
      break;
    case TextLayerPill:
      paint.kind = TextPaintPill;
      break;
    case TextLayerUnderline:
      if (layer.width <= 0) continue;
      paint.kind = TextPaintUnderline;
      break;
    case TextLayerWordGlow:
      paint = (TextPaint){TextPaintSilhouette, layer.radius * em * TextGlowSolidShare, CGPointZero, TextGlyphsAll,
                          TextWordPickSaidFading};
      blur = layer.radius * em * (1 - TextGlowSolidShare) * pixels;
      break;
    }
    [layers addPaint:paint layer:layer colour:colour blur:blur scene:scene frame:frame image:image region:region];
  }
  return layers;
}

@end
