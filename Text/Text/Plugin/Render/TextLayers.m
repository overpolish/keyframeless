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
  if (!TextRasterize(scene, paint, frame, image, painted, buffer.mutableBytes, width)) return;
  if (margin > 0) TextBlurMask(buffer.mutableBytes, width, height, width, blur);
  [_buffers addObject:buffer];
  size_t offset = (size_t)margin * width + (size_t)margin;
  RSMaskLayer layer = {{(const uint8_t *)buffer.bytes + offset, (NSUInteger)CGRectGetWidth(region),
                        (NSUInteger)CGRectGetHeight(region), width},
                       {0, 0},
                       TextSIMDColour(colour)};
  [_layers appendBytes:&layer length:sizeof(layer)];
}

+ (instancetype)layersForScene:(TextScene *)scene frame:(CGSize)frame image:(CGRect)image region:(CGRect)region {
  TextLayers *layers = [[self alloc] init];
  if (!scene || CGRectIsNull(region) || CGRectIsEmpty(region) || frame.width <= 0) return layers;
  TextLook *look = scene.state.look;
  CGFloat em = scene.em, pixels = CGRectGetWidth(image) / frame.width;
  if (look.background.on)
    [layers addPaint:(TextPaint){TextPaintBackground, 0, CGPointZero} colour:look.background.colour blur:0 scene:scene
               frame:frame image:image region:region];
  if (look.shadow.on) {
    TextShadowLook shadow = look.shadow;
    CGFloat angle = shadow.angle * M_PI / 180, distance = shadow.distance * em;
    CGPoint offset = CGPointMake(sin(angle) * distance, cos(angle) * distance);
    [layers addPaint:(TextPaint){TextPaintSilhouette, 0, offset} colour:shadow.colour
                blur:shadow.softness * em * pixels scene:scene frame:frame image:image region:region];
  }
  if (look.glow.on) {
    CGFloat radius = look.glow.radius * em;
    [layers addPaint:(TextPaint){TextPaintSilhouette, radius * TextGlowSolidShare, CGPointZero}
              colour:look.glow.colour
                blur:radius * (1 - TextGlowSolidShare) * pixels
               scene:scene frame:frame image:image region:region];
  }
  if (look.outline.on && look.outline.width > 0)
    [layers addPaint:(TextPaint){TextPaintOutline, 0, CGPointZero} colour:look.outline.colour blur:0 scene:scene
               frame:frame image:image region:region];
  [layers addPaint:(TextPaint){TextPaintFace, 0, CGPointZero} colour:scene.state.style.colour blur:0 scene:scene
             frame:frame image:image region:region];
  return layers;
}

@end
