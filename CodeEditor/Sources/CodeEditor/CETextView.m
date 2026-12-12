/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "CETextView.h"

@implementation CETextView

- (void)keyDown:(NSEvent *)event {
  if (self.keyHandler && self.keyHandler(event)) return;
  [super keyDown:event];
}

- (void)insertTab:(id)sender {
  [self insertText:@"  " replacementRange:self.selectedRange];
}

// A new line starts at the indent of the one it breaks.
- (void)insertNewline:(id)sender {
  NSString *string = self.string;
  NSRange line = [string lineRangeForRange:NSMakeRange(self.selectedRange.location, 0)];
  NSUInteger end = line.location;
  while (end < NSMaxRange(line) && end < self.selectedRange.location &&
         [NSCharacterSet.whitespaceCharacterSet characterIsMember:[string characterAtIndex:end]])
    ++end;
  NSString *indent = [string substringWithRange:NSMakeRange(line.location, end - line.location)];
  [self insertText:[@"\n" stringByAppendingString:indent] replacementRange:self.selectedRange];
}

@end
