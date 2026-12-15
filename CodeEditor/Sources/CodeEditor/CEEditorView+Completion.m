/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "CEEditorView_Private.h"

static const NSUInteger CECompletionLimit = 8;

@implementation CEEditorView (Completion)

// The word at the caret: letters, digits and underscores, with a directive's
// leading `#`; JSON words such as `ease-out` take hyphens too, and GLSL words
// dots, as SF Symbol names such as `pencil.and.outline` in a shader's title
// do.
- (NSRange)wordAtCaret {
  NSString *string = _text.string;
  NSUInteger caret = _text.selectedRange.location, start = caret;
  if (_text.selectedRange.length || caret > string.length) return NSMakeRange(NSNotFound, 0);
  NSMutableCharacterSet *letters = [NSMutableCharacterSet alphanumericCharacterSet];
  [letters addCharactersInString:self.language == CELanguageJSON ? @"_-" : @"_."];
  while (start > 0 && [letters characterIsMember:[string characterAtIndex:start - 1]]) --start;
  if (start > 0 && [string characterAtIndex:start - 1] == '#') --start;
  return NSMakeRange(start, caret - start);
}

- (void)updateList {
  [self updateListAsked:NO];
}

// Fixed completions wait for a word to be started unless asked for; those the
// host fits to the caret's place show at once.
- (void)updateListAsked:(BOOL)asked {
  _word = [self wordAtCaret];
  NSString *prefix = _word.location == NSNotFound ? @"" : [_text.string substringWithRange:_word];
  NSArray<CECompletion *> *placed =
      _word.location != NSNotFound && self.completionsAtCaret ? self.completionsAtCaret(_text.string, _word.location) : nil;
  NSArray<CECompletion *> *matches =
      prefix.length || asked || placed ? CECompletionsMatching(placed ?: self.completions, prefix, CECompletionLimit) : @[];
  if (!matches.count) {
    [self hideList];
    return;
  }
  _list.completions = matches;
  NSRange glyphs = [_text.layoutManager glyphRangeForCharacterRange:NSMakeRange(_word.location, 0) actualCharacterRange:NULL];
  NSRect caret = [_text.layoutManager boundingRectForGlyphRange:NSMakeRange(glyphs.location, 0) inTextContainer:_text.textContainer];
  NSPoint origin = [_text convertPoint:NSMakePoint(NSMinX(caret) + _text.textContainerInset.width,
                                                   NSMaxY(caret) + _text.textContainerInset.height + 2)
                                toView:self];
  NSSize size = _list.fittingSize;
  CGFloat x = MIN(MAX(origin.x, 4), MAX(NSWidth(self.bounds) - size.width - 4, 4));
  CGFloat y = origin.y - size.height;
  if (y < 4) y = origin.y + 20;
  _list.frame = NSMakeRect(x, y, size.width, size.height);
  _list.hidden = NO;
}

- (void)hideList {
  _list.hidden = YES;
  _list.completions = @[];
}

- (NSArray<CECompletion *> *)shownCompletions {
  return _list.hidden ? @[] : _list.completions;
}

- (BOOL)handleListKey:(NSEvent *)event {
  if (_list.hidden) {
    NSEventModifierFlags modifiers = event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask;
    BOOL controlSpace = event.keyCode == 49 && modifiers == NSEventModifierFlagControl;
    if (!controlSpace && !(event.keyCode == 53 && !modifiers)) return NO;
    [self updateListAsked:YES];
    return YES;
  }
  NSUInteger count = _list.completions.count;
  switch (event.keyCode) {
  case 125: // down
    _list.selected = (_list.selected + 1) % count;
    return YES;
  case 126: // up
    _list.selected = (_list.selected + count - 1) % count;
    return YES;
  case 36: // return
  case 48: // tab
    [self accept:_list.completions[_list.selected]];
    return YES;
  case 53: // escape
    [self hideList];
    return YES;
  }
  return NO;
}

- (void)accept:(CECompletion *)completion {
  NSRange word = [self wordAtCaret];
  if (word.location != NSNotFound) [_text insertText:completion.insert replacementRange:word];
  [self hideList];
}

@end
