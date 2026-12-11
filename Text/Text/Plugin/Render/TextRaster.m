/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRaster.h"

#import "TextLayout.h"

BOOL TextRasterizeTile(NSString *text, CGPoint position, CGRect image, CGRect tile, void *pixels,
                       size_t bytesPerRow) {
  size_t width = (size_t)CGRectGetWidth(tile), height = (size_t)CGRectGetHeight(tile);
  if (!width || !height || bytesPerRow < width * 4) return NO;
  memset(pixels, 0, bytesPerRow * height);
  if (!text.length) return YES;

  CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGContextRef context = CGBitmapContextCreate(pixels, width, height, 8, bytesPerRow, space,
                                               (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
  CGColorSpaceRelease(space);
  if (!context) return NO;
  // A bitmap context stores its top row first, but FxPlug textures start at the
  // tile's bottom edge (docs/host/coordinates.md). Flipping the CTM makes the
  // first stored row the bottom one while glyphs stay upright in pixel space.
  CGContextTranslateCTM(context, 0, height);
  CGContextScaleCTM(context, 1, -1);
  // Frame space starts at the image's bottom-left corner.
  CGContextTranslateCTM(context, CGRectGetMinX(image) - CGRectGetMinX(tile), CGRectGetMinY(image) - CGRectGetMinY(tile));
  TextLayoutDraw(text, image.size, position, context);
  CGContextRelease(context);
  return YES;
}
