/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRaster.h"

#import <Accelerate/Accelerate.h>

BOOL TextRasterize(TextScene *scene, TextPaint paint, TextLayer *layer, CGSize frame, CGRect image, CGRect region,
                   uint8_t *coverage, size_t bytesPerRow) {
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region);
  if (!width || !height || bytesPerRow < width || frame.width <= 0 || frame.height <= 0) return NO;
  memset(coverage, 0, bytesPerRow * height);
  if (!scene) return YES;

  // An alpha-only context records how much of each pixel the paint covers.
  // The colour is applied on the GPU, in the output's own format.
  CGContextRef context =
      CGBitmapContextCreate(coverage, width, height, 8, bytesPerRow, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
  if (!context) return NO;
  // A bitmap context stores its top row first, but FxPlug textures start at the
  // region's bottom edge (docs/host/coordinates.md). Flipping the CTM makes the
  // first stored row the bottom one while glyphs stay upright in pixel space.
  CGContextTranslateCTM(context, 0, height);
  CGContextScaleCTM(context, 1, -1);
  // Frame space starts at the image's bottom-left corner and reaches its
  // top-right one whatever resolution the host renders at.
  CGContextTranslateCTM(context, CGRectGetMinX(image) - CGRectGetMinX(region),
                        CGRectGetMinY(image) - CGRectGetMinY(region));
  CGContextScaleCTM(context, CGRectGetWidth(image) / frame.width, CGRectGetHeight(image) / frame.height);
  [scene paint:paint layer:layer inContext:context];
  CGContextRelease(context);
  return YES;
}

// Three box blurs make a close Gaussian; each spreads a third of the radius.
static uint32_t TextBlurBox(CGFloat radius) {
  return radius > 0 ? (uint32_t)ceil(radius / 3) : 0;
}

size_t TextBlurReach(CGFloat radius) {
  return 3 * (size_t)TextBlurBox(radius);
}

void TextBlurMask(uint8_t *coverage, size_t width, size_t height, size_t bytesPerRow, CGFloat radius) {
  uint32_t box = TextBlurBox(radius);
  if (!box || !width || !height) return;
  uint32_t kernel = box * 2 + 1;
  NSMutableData *scratch = [NSMutableData dataWithLength:bytesPerRow * height];
  vImage_Buffer image = {coverage, height, width, bytesPerRow};
  vImage_Buffer other = {scratch.mutableBytes, height, width, bytesPerRow};
  for (int pass = 0; pass < 3; ++pass) {
    vImageBoxConvolve_Planar8(&image, &other, NULL, 0, 0, kernel, kernel, 0, kvImageBackgroundColorFill);
    vImage_Buffer swap = image;
    image = other;
    other = swap;
  }
  // An odd number of passes leaves the result in the scratch buffer.
  if (image.data != coverage)
    for (size_t row = 0; row < height; ++row)
      memcpy(coverage + row * bytesPerRow, (uint8_t *)image.data + row * bytesPerRow, width);
}
