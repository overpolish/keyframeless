/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

#import "TextLayout.h"

NS_ASSUME_NONNULL_BEGIN

// Editing text in place, as plain functions of the text and a selection so
// they run without a host. Indices are UTF-16 offsets; moves and deletes step
// over whole composed characters.

// `anchor` is where a selection started and `caret` where it ends, which
// moves; they are equal for a bare caret.
typedef struct {
  NSUInteger anchor;
  NSUInteger caret;
} TextSelection;

static inline TextSelection TextCaretAt(NSUInteger index) {
  return (TextSelection){index, index};
}

static inline TextSelection TextSelectionOfRange(NSRange range) {
  return (TextSelection){range.location, NSMaxRange(range)};
}

static inline NSRange TextSelectionRange(TextSelection selection) {
  NSUInteger start = MIN(selection.anchor, selection.caret), end = MAX(selection.anchor, selection.caret);
  return NSMakeRange(start, end - start);
}

// Within `length`, for when the text changed from elsewhere.
static inline TextSelection TextSelectionClamped(TextSelection selection, NSUInteger length) {
  return (TextSelection){MIN(selection.anchor, length), MIN(selection.caret, length)};
}

// The word at `index`, or the word ending there at the text's end; where
// there is no word, the character at `index`, so a double-click on a space
// selects it.
NSRange TextWordRangeAtIndex(NSString *text, NSUInteger index);
// The paragraph at `index`, without the line break that ends it.
NSRange TextParagraphRangeAtIndex(NSString *text, NSUInteger index);

// What a key did.
typedef NS_ENUM(NSInteger, TextKeyResult) {
  // Not an editing key: the host keeps it.
  TextKeyIgnored,
  // The selection may have moved; the text is the same.
  TextKeyMoved,
  // The text changed.
  TextKeyEdited,
  // Escape: editing ends.
  TextKeyEnded,
};

// Applies one key, as AppKit reports it, to `text` and `selection`.
// Characters replace the selection, Return adds a line break, Delete and
// forward delete remove the selection or one character, and the arrows move
// the caret, extending the selection with `extend`. Up and down follow
// `layout`'s lines, or go to the start and end without one.
TextKeyResult TextApplyKey(unichar key, BOOL extend, NSString *__strong _Nonnull *_Nonnull text,
                           TextSelection *selection, TextLayout *_Nullable layout);

NS_ASSUME_NONNULL_END
