/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// Adapted from Legacy's KKCodeGutterView.

#import "CEGutterView.h"

#import "CETheme.h"

@implementation CEGutterView

- (BOOL)isFlipped {
  return YES;
}

- (void)drawRect:(NSRect)dirtyRect {
  [CEBackground() setFill];
  NSRectFill(self.bounds);
  [CEBorder() setFill];
  NSRectFill(NSMakeRect(NSMaxX(self.bounds) - 1, 0, 1, NSHeight(self.bounds)));
  NSTextView *text = self.textView;
  if (!text) return;
  NSLayoutManager *layout = text.layoutManager;
  NSString *string = text.string;
  CGFloat inset = text.textContainerInset.height;
  NSRect visible = text.visibleRect;
  NSFont *font = [NSFont monospacedDigitSystemFontOfSize:10 weight:NSFontWeightRegular];
  NSDictionary *plain = @{NSFontAttributeName : font, NSForegroundColorAttributeName : CEComment()};
  NSDictionary *error = @{NSFontAttributeName : font, NSForegroundColorAttributeName : CEError()};
  if (!string.length) {
    [@"1" drawAtPoint:NSMakePoint(NSWidth(self.bounds) - 14, inset - NSMinY(visible) + 1) withAttributes:plain];
    return;
  }
  NSRange glyphs = [layout glyphRangeForBoundingRect:visible inTextContainer:text.textContainer];
  NSRange characters = [layout characterRangeForGlyphRange:glyphs actualGlyphRange:NULL];
  NSUInteger number = 1;
  for (NSUInteger i = 0; i < characters.location; ++i)
    if ([string characterAtIndex:i] == '\n') ++number;
  for (NSUInteger glyph = glyphs.location; glyph < NSMaxRange(glyphs);) {
    NSRange line = [string lineRangeForRange:NSMakeRange([layout characterIndexForGlyphAtIndex:glyph], 0)];
    NSRange lineGlyphs = [layout glyphRangeForCharacterRange:line actualCharacterRange:NULL];
    NSRect fragment = [layout lineFragmentRectForGlyphAtIndex:lineGlyphs.location effectiveRange:NULL];
    CGFloat y = NSMinY(fragment) + inset - NSMinY(visible);
    BOOL flagged = (NSInteger)number == self.errorLine;
    if (flagged) {
      [[CEError() colorWithAlphaComponent:0.16] setFill];
      NSRectFill(NSMakeRect(0, y, NSWidth(self.bounds), NSHeight(fragment)));
    }
    NSString *label = @(number).stringValue;
    NSDictionary *attributes = flagged ? error : plain;
    [label drawAtPoint:NSMakePoint(NSWidth(self.bounds) - [label sizeWithAttributes:attributes].width - 6, y + 1)
        withAttributes:attributes];
    ++number;
    if (!lineGlyphs.length) break;
    glyph = NSMaxRange(lineGlyphs);
  }
}

@end
