/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "CETextView.h"

@implementation CETextView

- (NSPasteboard *)pasteboard {
  return _pasteboard ?: NSPasteboard.generalPasteboard;
}

- (void)paste:(id)sender {
  NSString *text = [self.pasteboard stringForType:NSPasteboardTypeString];
  if (!text.length) return;
  if (self.pasteHandler && self.pasteHandler(text)) return;
  [self insertText:text replacementRange:self.selectedRange];
}

- (void)copy:(id)sender {
  NSRange selected = self.selectedRange;
  if (!selected.length) return;
  [self.pasteboard clearContents];
  [self.pasteboard setString:[self.string substringWithRange:selected] forType:NSPasteboardTypeString];
}

- (void)cut:(id)sender {
  if (!self.selectedRange.length) return;
  [self copy:sender];
  [self insertText:@"" replacementRange:self.selectedRange];
}

- (BOOL)performKeyEquivalent:(NSEvent *)event {
  if (self.window.firstResponder != self) return [super performKeyEquivalent:event];
  NSEventModifierFlags modifiers = event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask;
  NSString *key = event.charactersIgnoringModifiers.lowercaseString;
  if (modifiers == (NSEventModifierFlagCommand | NSEventModifierFlagShift) && [key isEqualToString:@"z"]) {
    [self.undoManager redo];
    return YES;
  }
  if (modifiers != NSEventModifierFlagCommand) return [super performKeyEquivalent:event];
  if ([key isEqualToString:@"a"]) [self selectAll:nil];
  else if ([key isEqualToString:@"c"]) [self copy:nil];
  else if ([key isEqualToString:@"v"]) [self paste:nil];
  else if ([key isEqualToString:@"x"]) [self cut:nil];
  else if ([key isEqualToString:@"z"]) [self.undoManager undo];
  else return [super performKeyEquivalent:event];
  return YES;
}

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
