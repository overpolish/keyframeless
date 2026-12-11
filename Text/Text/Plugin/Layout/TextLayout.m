/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayout.h"

// The framesetter for the text as styled, and the box it lays out in. Returns
// NULL for empty text or a degenerate frame or size.
static CTFramesetterRef TextFramesetter(NSString *text, TextStyle *style, CGSize frame, CGPoint position,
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
  // Lines wrap at the frame's width; the box is as wide as the longest line.
  CGSize size = CTFramesetterSuggestFrameSizeWithConstraints(framesetter, CFRangeMake(0, 0), NULL,
                                                             CGSizeMake(frame.width, CGFLOAT_MAX), NULL);
  size = CGSizeMake(ceil(size.width), ceil(size.height));
  *box = CGRectMake(position.x * frame.width - size.width / 2, position.y * frame.height - size.height / 2,
                    size.width, size.height);
  return framesetter;
}

CGRect TextLayoutBox(NSString *text, TextStyle *style, CGSize frame, CGPoint position) {
  CGRect box = CGRectNull;
  CTFramesetterRef framesetter = TextFramesetter(text, style, frame, position, &box);
  if (framesetter) CFRelease(framesetter);
  return box;
}

// Overhang allowance as a share of the type size: room for italics, swashes
// and accents that reach past the typographic box, and for anti-aliasing.
static const CGFloat TextOverhangOfTypeSize = 0.25;

CGRect TextLayoutDrawBounds(NSString *text, TextStyle *style, CGSize frame, CGPoint position) {
  CGRect box = TextLayoutBox(text, style, frame, position);
  if (CGRectIsNull(box)) return box;
  CGFloat overhang = style.size * TextOverhangOfTypeSize;
  return CGRectInset(box, -overhang, -overhang);
}

void TextLayoutDraw(NSString *text, TextStyle *style, CGSize frame, CGPoint position, CGContextRef context) {
  CGRect box = CGRectNull;
  CTFramesetterRef framesetter = TextFramesetter(text, style, frame, position, &box);
  if (!framesetter) return;
  CGPathRef path = CGPathCreateWithRect(box, NULL);
  CTFrameRef layout = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), path, NULL);
  CTFrameDraw(layout, context);
  CFRelease(layout);
  CGPathRelease(path);
  CFRelease(framesetter);
}
