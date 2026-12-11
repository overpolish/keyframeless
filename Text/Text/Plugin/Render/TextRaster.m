/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRaster.h"

#import "TextLayout.h"

BOOL TextRasterizeTile(NSString *text, TextStyle *style, TextPlacement placement, CGSize frame, CGRect image,
                       CGRect tile, uint8_t *coverage, size_t bytesPerRow) {
  size_t width = (size_t)CGRectGetWidth(tile), height = (size_t)CGRectGetHeight(tile);
  if (!width || !height || bytesPerRow < width || frame.width <= 0 || frame.height <= 0) return NO;
  memset(coverage, 0, bytesPerRow * height);
  if (!text.length) return YES;

  // An alpha-only context records how much of each pixel the glyphs cover.
  // The colour is applied on the GPU, in the output's own format.
  CGContextRef context =
      CGBitmapContextCreate(coverage, width, height, 8, bytesPerRow, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
  if (!context) return NO;
  // A bitmap context stores its top row first, but FxPlug textures start at the
  // tile's bottom edge (docs/host/coordinates.md). Flipping the CTM makes the
  // first stored row the bottom one while glyphs stay upright in pixel space.
  CGContextTranslateCTM(context, 0, height);
  CGContextScaleCTM(context, 1, -1);
  // Frame space starts at the image's bottom-left corner and reaches its
  // top-right one whatever resolution the host renders at.
  CGContextTranslateCTM(context, CGRectGetMinX(image) - CGRectGetMinX(tile), CGRectGetMinY(image) - CGRectGetMinY(tile));
  CGContextScaleCTM(context, CGRectGetWidth(image) / frame.width, CGRectGetHeight(image) / frame.height);
  TextLayoutDraw(text, style, frame, placement, context);
  CGContextRelease(context);
  return YES;
}
