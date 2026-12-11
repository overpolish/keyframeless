/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayout.h"

// The framesetter for the text as styled, and the box it lays out in. Returns
// NULL for empty text or a degenerate frame or size.
static CTFramesetterRef TextFramesetter(NSString *text, TextStyle *style, CGSize frame, TextPlacement placement,
                                        CGRect *box) {
  if (!text.length || frame.width <= 0 || frame.height <= 0 || !(style.size > 0)) return NULL;
  CTFontRef font = [style createFont];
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

  CTFramesetterRef framesetter = CTFramesetterCreateWithAttributedString((__bridge CFAttributedStringRef)string);
  // Lines wrap at the box's width when it has one, and otherwise at the
  // frame's, with the box as wide as the longest line.
  BOOL fixed = placement.width > 0;
  CGSize size = CTFramesetterSuggestFrameSizeWithConstraints(
      framesetter, CFRangeMake(0, 0), NULL, CGSizeMake(fixed ? placement.width : frame.width, CGFLOAT_MAX), NULL);
  size = CGSizeMake(fixed ? placement.width : ceil(size.width), ceil(size.height));
  CGPoint centre = CGPointMake(placement.position.x * frame.width, placement.position.y * frame.height);
  *box = CGRectMake(centre.x - size.width / 2, centre.y - size.height / 2, size.width, size.height);
  return framesetter;
}

CGRect TextLayoutBox(NSString *text, TextStyle *style, CGSize frame, TextPlacement placement) {
  CGRect box = CGRectNull;
  CTFramesetterRef framesetter = TextFramesetter(text, style, frame, placement, &box);
  if (framesetter) CFRelease(framesetter);
  return box;
}

// Overhang allowance as a share of the type size: room for italics, swashes
// and accents that reach past the typographic box, and for anti-aliasing.
static const CGFloat TextOverhangOfTypeSize = 0.25;

CGRect TextLayoutDrawBounds(NSString *text, TextStyle *style, CGSize frame, TextPlacement placement) {
  CGRect box = TextLayoutBox(text, style, frame, placement);
  if (CGRectIsNull(box)) return box;
  CGFloat overhang = style.size * TextOverhangOfTypeSize;
  return CGRectInset(box, -overhang, -overhang);
}

void TextLayoutDraw(NSString *text, TextStyle *style, CGSize frame, TextPlacement placement, CGContextRef context) {
  CGRect box = CGRectNull;
  CTFramesetterRef framesetter = TextFramesetter(text, style, frame, placement, &box);
  if (!framesetter) return;
  CGPathRef path = CGPathCreateWithRect(box, NULL);
  CTFrameRef layout = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, NULL);
  CTFrameDraw(layout, context);
  CFRelease(layout);
  CGPathRelease(path);
  CFRelease(framesetter);
}
