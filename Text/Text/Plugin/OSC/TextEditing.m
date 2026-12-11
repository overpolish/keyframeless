/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextEditing.h"

#import <AppKit/AppKit.h>

NSRange TextWordRangeAtIndex(NSString *text, NSUInteger index) {
  index = MIN(index, text.length);
  __block NSRange found = NSMakeRange(NSNotFound, 0);
  [text enumerateSubstringsInRange:NSMakeRange(0, text.length)
                           options:NSStringEnumerationByWords | NSStringEnumerationSubstringNotRequired
                        usingBlock:^(NSString *__unused word, NSRange range, NSRange __unused enclosing, BOOL *stop) {
                          if (range.location > index) {
                            *stop = YES;
                          } else if (index < NSMaxRange(range) ||
                                     (index == text.length && index == NSMaxRange(range))) {
                            found = range;
                            *stop = YES;
                          }
                        }];
  if (found.location != NSNotFound) return found;
  if (index < text.length) return [text rangeOfComposedCharacterSequenceAtIndex:index];
  return NSMakeRange(index, 0);
}

NSRange TextParagraphRangeAtIndex(NSString *text, NSUInteger index) {
  NSUInteger start = 0, end = 0, contentsEnd = 0;
  [text getParagraphStart:&start end:&end contentsEnd:&contentsEnd forRange:NSMakeRange(MIN(index, text.length), 0)];
  return NSMakeRange(start, contentsEnd - start);
}

static NSUInteger PreviousIndex(NSString *text, NSUInteger index) {
  return index == 0 ? 0 : [text rangeOfComposedCharacterSequenceAtIndex:index - 1].location;
}

static NSUInteger NextIndex(NSString *text, NSUInteger index) {
  return index >= text.length ? text.length : NSMaxRange([text rangeOfComposedCharacterSequenceAtIndex:index]);
}

// Replaces the selection, or `range` when the selection is empty, leaving a
// caret after the inserted text.
static TextKeyResult Replace(NSString *__strong *text, TextSelection *selection, NSRange range, NSString *insert) {
  NSRange selected = TextSelectionRange(*selection);
  if (selected.length) range = selected;
  if (!range.length && !insert.length) return TextKeyMoved;
  *text = [*text stringByReplacingCharactersInRange:range withString:insert];
  *selection = TextCaretAt(range.location + insert.length);
  return TextKeyEdited;
}

// A move to `index`, keeping the anchor when extending. Without extending, a
// sideways move from a selection collapses it to the side moved towards.
static TextKeyResult Move(TextSelection *selection, NSUInteger index, BOOL extend, NSInteger sideways) {
  NSRange selected = TextSelectionRange(*selection);
  if (!extend && selected.length && sideways) index = sideways < 0 ? selected.location : NSMaxRange(selected);
  *selection = extend ? (TextSelection){selection->anchor, index} : TextCaretAt(index);
  return TextKeyMoved;
}

// Keys that type: printable characters, never control characters, lone
// surrogate halves or AppKit's function keys.
static BOOL Typeable(unichar key) {
  return key >= 0x20 && key != 0x7F && !CFStringIsSurrogateHighCharacter(key) &&
         !CFStringIsSurrogateLowCharacter(key) && !(key >= 0xF700 && key <= 0xF8FF);
}

TextKeyResult TextApplyKey(unichar key, BOOL extend, NSString *__strong *text, TextSelection *selection,
                           TextLayout *layout) {
  *selection = TextSelectionClamped(*selection, (*text).length);
  NSUInteger caret = selection->caret, length = (*text).length;
  switch (key) {
  case 0x1B:
    return TextKeyEnded;
  case '\r':
  case '\n':
  case 0x03: // Enter
    return Replace(text, selection, NSMakeRange(caret, 0), @"\n");
  case 0x7F:
  case 0x08:
    return Replace(text, selection, NSMakeRange(PreviousIndex(*text, caret), caret - PreviousIndex(*text, caret)), @"");
  case NSDeleteFunctionKey:
    return Replace(text, selection, NSMakeRange(caret, NextIndex(*text, caret) - caret), @"");
  case NSLeftArrowFunctionKey:
    return Move(selection, PreviousIndex(*text, caret), extend, -1);
  case NSRightArrowFunctionKey:
    return Move(selection, NextIndex(*text, caret), extend, 1);
  case NSUpArrowFunctionKey:
    return Move(selection, layout ? [layout indexFromIndex:caret movingLines:-1] : 0, extend, 0);
  case NSDownArrowFunctionKey:
    return Move(selection, layout ? [layout indexFromIndex:caret movingLines:1] : length, extend, 0);
  default:
    if (!Typeable(key)) return TextKeyIgnored;
    return Replace(text, selection, NSMakeRange(caret, 0), [NSString stringWithCharacters:&key length:1]);
  }
}
