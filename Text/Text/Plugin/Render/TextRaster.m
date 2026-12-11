/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRaster.h"

#import <CoreText/CoreText.h>

// Type size as a share of the frame height, so the text keeps its place in
// the picture when the host renders a reduced-resolution preview.
static const CGFloat TextSizeOfFrameHeight = 0.1;

BOOL TextRasterizeTile(NSString *text, CGRect image, CGRect tile, void *pixels, size_t bytesPerRow) {
  size_t width = (size_t)CGRectGetWidth(tile), height = (size_t)CGRectGetHeight(tile);
  if (!width || !height || bytesPerRow < width * 4) return NO;
  memset(pixels, 0, bytesPerRow * height);
  if (!text.length) return YES;

  CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGContextRef context = CGBitmapContextCreate(pixels, width, height, 8, bytesPerRow, space,
                                               kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
  CGColorSpaceRelease(space);
  if (!context) return NO;
  // A bitmap context stores its top row first, but FxPlug textures start at the
  // tile's bottom edge (docs/host/coordinates.md). Flipping the CTM makes the
  // first stored row the bottom one while glyphs stay upright in pixel space.
  CGContextTranslateCTM(context, 0, height);
  CGContextScaleCTM(context, 1, -1);
  CGContextTranslateCTM(context, -CGRectGetMinX(tile), -CGRectGetMinY(tile));

  CTFontRef font = CTFontCreateUIFontForLanguage(kCTFontUIFontSystem,
                                                 CGRectGetHeight(image) * TextSizeOfFrameHeight, NULL);
  CTTextAlignment alignment = kCTTextAlignmentCenter;
  CTParagraphStyleSetting setting = {kCTParagraphStyleSpecifierAlignment, sizeof(alignment), &alignment};
  CTParagraphStyleRef paragraph = CTParagraphStyleCreate(&setting, 1);
  CGColorRef white = CGColorCreateSRGB(1, 1, 1, 1);
  NSAttributedString *string = [[NSAttributedString alloc]
      initWithString:text
          attributes:@{
            (__bridge NSString *)kCTFontAttributeName : (__bridge id)font,
            (__bridge NSString *)kCTForegroundColorAttributeName : (__bridge id)white,
            (__bridge NSString *)kCTParagraphStyleAttributeName : (__bridge id)paragraph,
          }];
  CFRelease(font);
  CFRelease(paragraph);
  CGColorRelease(white);

  // Lay the lines out in a box as tall as they need, centred in the frame.
  CTFramesetterRef framesetter = CTFramesetterCreateWithAttributedString((__bridge CFAttributedStringRef)string);
  CGSize size = CTFramesetterSuggestFrameSizeWithConstraints(
      framesetter, CFRangeMake(0, 0), NULL, CGSizeMake(CGRectGetWidth(image), CGFLOAT_MAX), NULL);
  CGRect box = CGRectMake(CGRectGetMinX(image), CGRectGetMidY(image) - ceil(size.height) / 2,
                          CGRectGetWidth(image), ceil(size.height));
  CGPathRef path = CGPathCreateWithRect(box, NULL);
  CTFrameRef frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, NULL);
  CTFrameDraw(frame, context);
  CFRelease(frame);
  CGPathRelease(path);
  CFRelease(framesetter);
  CGContextRelease(context);
  return YES;
}
