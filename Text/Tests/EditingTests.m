/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Editing on the picture without a host: where the caret and selection sit
// in the layout, and what each key does to the text.
#import <AppKit/AppKit.h>

#import "TestSupport.h"
#import "TextEditing.h"

static NSString *const ThreeLines = @"A\nmuch longer line\nmiddle";

static TextLayout *LeftLayout(NSString *text, CGFloat width) {
  return Layout(text, MakeStyle(@"Helvetica Neue", 80), Aligned(Centre, width, TextAlignmentLeft, TextAnchorMiddle));
}

static CGPoint CaretMiddle(TextLayout *layout, NSUInteger index) {
  CGRect caret = [layout caretRectForIndex:index];
  return CGPointMake(CGRectGetMinX(caret), CGRectGetMidY(caret));
}

// Every insertion point has a caret of its own that a press on it finds
// again, including both sides of each line break, and each caret stands on
// its line.
static void testCaretsAndPressesAgree(void) {
  TextLayout *layout = LeftLayout(ThreeLines, 0);
  for (NSUInteger index = 0; index <= ThreeLines.length; ++index)
    assert([layout indexAtPoint:CaretMiddle(layout, index)] == index);
  CGRect start = [layout caretRectForIndex:2], line = layout.lines[1].typographicBounds;
  assert(Near(CGRectGetMinX(start), CGRectGetMinX(line), 0.5));
  assert(Near(CGRectGetMinY(start), CGRectGetMinY(line), 0.01) && Near(CGRectGetHeight(start), CGRectGetHeight(line), 0.01));
  // Presses beyond the text find its nearest insertion point.
  assert([layout indexAtPoint:CGPointMake(-1e4, 1e4)] == 0);
  assert([layout indexAtPoint:CGPointMake(1e4, -1e4)] == ThreeLines.length);
}

// Text ending in a line break has an empty last line one advance below the
// last laid-out one, which a caret and a press reach.
static void testAFinalBreakHasAnEmptyLine(void) {
  TextLayout *layout = LeftLayout(@"Hello\n", 0);
  CGRect empty = [layout caretRectForIndex:6], last = [layout caretRectForIndex:0];
  assert(Near(CGRectGetMinX(empty), CGRectGetMinX(layout.box), 0.01));
  assert(Near(CGRectGetMinY(last) - CGRectGetMinY(empty), layout.lines[0].typographicBounds.size.height, 0.01));
  assert([layout indexAtPoint:CaretMiddle(layout, 6)] == 6);
  assert([layout indexFromIndex:6 movingLines:-1] == 0 && [layout indexFromIndex:0 movingLines:1] == 6);
}

// A press past the end of a wrapped line stops before the space it wrapped
// at, not at the start of the next line.
static void testWrappedLinesEndBeforeTheirSpace(void) {
  TextLayout *layout = LeftLayout(@"one two three", 340);
  assert(layout.lines.count >= 2);
  TextLine *first = layout.lines[0];
  assert(first.insertionEnd == NSMaxRange(first.range) - 1);
  assert([layout indexAtPoint:CGPointMake(1e4, CGRectGetMidY(first.bounds))] == first.insertionEnd);
}

// A selection covers its share of each line it touches, line high; a
// selected line break shows past the line's end.
static void testSelectionsCoverEachLine(void) {
  TextLayout *layout = LeftLayout(ThreeLines, 0);
  NSArray<NSValue *> *rects = [layout selectionRectsForRange:NSMakeRange(4, 17)];
  assert(rects.count == 2);
  CGRect first = rects[0].rectValue, second = rects[1].rectValue;
  TextLine *long_ = layout.lines[1], *last = layout.lines[2];
  assert(Near(CGRectGetMinX(first), [long_ offsetForIndex:4], 0.01));
  assert(Near(CGRectGetMaxX(first), CGRectGetMaxX(long_.bounds) + 20, 0.5));
  assert(Near(CGRectGetMinY(first), CGRectGetMinY(long_.typographicBounds), 0.01));
  assert(Near(CGRectGetMinX(second), CGRectGetMinX(last.bounds), 0.5) && CGRectGetWidth(second) > 0);
  assert(Near(CGRectGetMaxX(second), [last offsetForIndex:21], 0.01));
  assert(![layout selectionRectsForRange:NSMakeRange(3, 0)].count);
}

// Up and down keep the caret's x on the next line, and go to the start or
// end of the text past the first or last line.
static void testLineMovesKeepTheCaretsPlace(void) {
  TextLayout *layout = LeftLayout(ThreeLines, 0);
  NSUInteger down = [layout indexFromIndex:4 movingLines:1];
  assert(down > 19 && down < 24);
  assert(Near(CGRectGetMinX([layout caretRectForIndex:down]), CGRectGetMinX([layout caretRectForIndex:4]), 40));
  assert([layout indexFromIndex:4 movingLines:-1] <= 1);
  assert([layout indexFromIndex:1 movingLines:-1] == 0);
  assert([layout indexFromIndex:20 movingLines:1] == ThreeLines.length);
}

// With no text the caret stands at Position, below it when the top is
// anchored and above it when the bottom is.
static void testEmptyTextHasACaretAtPosition(void) {
  TextStyle *style = MakeStyle(@"Helvetica Neue", 80);
  CGRect top = [TextLayout caretRectForEmptyTextWithStyle:style
                                                    frame:Frame.size
                                                placement:Aligned(Centre, 0, TextAlignmentLeft, TextAnchorTop)];
  CGRect bottom = [TextLayout caretRectForEmptyTextWithStyle:style
                                                       frame:Frame.size
                                                   placement:Aligned(Centre, 0, TextAlignmentLeft, TextAnchorBottom)];
  assert(Near(CGRectGetMaxY(top), 540, 0.01) && Near(CGRectGetMinY(bottom), 540, 0.01));
  assert(Near(CGRectGetMinX(top), 960, 0.01) && CGRectGetHeight(top) > 60);
}

static TextKeyResult Key(unichar key, BOOL extend, NSString **text, TextSelection *selection) {
  NSString *edited = *text;
  TextKeyResult result = TextApplyKey(key, extend, &edited, selection, nil);
  *text = edited;
  return result;
}

// Characters replace the selection and Return breaks the line, leaving the
// caret after what was typed.
static void testTypingReplacesTheSelection(void) {
  NSString *text = @"Hello world";
  TextSelection selection = {6, 11};
  assert(Key('y', NO, &text, &selection) == TextKeyEdited);
  assert([text isEqualToString:@"Hello y"] && selection.anchor == 7 && selection.caret == 7);
  assert(Key('\r', NO, &text, &selection) == TextKeyEdited && Key(0x03, NO, &text, &selection) == TextKeyEdited);
  assert([text isEqualToString:@"Hello y\n\n"] && selection.caret == 9);
}

// Delete and forward delete remove a whole composed character, or the
// selection; at the ends of the text they change nothing.
static void testDeletesRemoveWholeCharacters(void) {
  NSString *text = @"a\U0001F44Db";
  TextSelection selection = TextCaretAt(3);
  assert(Key(0x7F, NO, &text, &selection) == TextKeyEdited && [text isEqualToString:@"ab"] && selection.caret == 1);
  text = @"e\u0301x";
  selection = TextCaretAt(0);
  assert(Key(NSDeleteFunctionKey, NO, &text, &selection) == TextKeyEdited && [text isEqualToString:@"x"]);
  assert(Key(0x7F, NO, &text, &selection) == TextKeyMoved && [text isEqualToString:@"x"]);
  selection = (TextSelection){1, 0};
  assert(Key(NSDeleteFunctionKey, NO, &text, &selection) == TextKeyEdited && !text.length);
}

// Arrows step over whole characters; Shift extends from the anchor, and
// without it a sideways move collapses a selection to that side.
static void testArrowsMoveAndExtend(void) {
  NSString *text = @"a\U0001F44Db";
  TextSelection selection = TextCaretAt(1);
  assert(Key(NSRightArrowFunctionKey, NO, &text, &selection) == TextKeyMoved && selection.caret == 3);
  assert(Key(NSLeftArrowFunctionKey, YES, &text, &selection) == TextKeyMoved);
  assert(Key(NSLeftArrowFunctionKey, YES, &text, &selection) == TextKeyMoved);
  assert(selection.anchor == 3 && selection.caret == 0);
  Key(NSRightArrowFunctionKey, NO, &text, &selection);
  assert(selection.anchor == 3 && selection.caret == 3);
  selection = (TextSelection){1, 3};
  Key(NSLeftArrowFunctionKey, NO, &text, &selection);
  assert(selection.anchor == 1 && selection.caret == 1);
  Key(NSDownArrowFunctionKey, NO, &text, &selection);
  assert(selection.caret == 4);
  Key(NSUpArrowFunctionKey, YES, &text, &selection);
  assert(selection.anchor == 4 && selection.caret == 0);
}

// Keys that do not edit stay the host's; Escape ends editing.
static void testOtherKeysStayTheHosts(void) {
  NSString *text = @"Text";
  TextSelection selection = TextCaretAt(4);
  unichar ignored[] = {'\t', 0x05, NSF1FunctionKey, 0xD83D};
  for (size_t i = 0; i < sizeof(ignored) / sizeof(*ignored); ++i)
    assert(Key(ignored[i], NO, &text, &selection) == TextKeyIgnored);
  assert(Key(0x1B, NO, &text, &selection) == TextKeyEnded && [text isEqualToString:@"Text"]);
  // A selection left past the text by an edit elsewhere is pulled back in.
  selection = TextCaretAt(40);
  assert(Key('!', NO, &text, &selection) == TextKeyEdited && [text isEqualToString:@"Text!"]);
}

// A double-click selects a word, or the space it landed on; a triple-click
// the paragraph without its line break.
static void testWordsAndParagraphs(void) {
  NSString *text = @"Hello world\nnext line";
  assert(NSEqualRanges(TextWordRangeAtIndex(text, 2), NSMakeRange(0, 5)));
  assert(NSEqualRanges(TextWordRangeAtIndex(text, 5), NSMakeRange(5, 1)));
  assert(NSEqualRanges(TextWordRangeAtIndex(text, text.length), NSMakeRange(17, 4)));
  assert(NSEqualRanges(TextParagraphRangeAtIndex(text, 3), NSMakeRange(0, 11)));
  assert(NSEqualRanges(TextParagraphRangeAtIndex(text, 14), NSMakeRange(12, 9)));
}

int main(void) {
  @autoreleasepool {
    testCaretsAndPressesAgree();
    testAFinalBreakHasAnEmptyLine();
    testWrappedLinesEndBeforeTheirSpace();
    testSelectionsCoverEachLine();
    testLineMovesKeepTheCaretsPlace();
    testEmptyTextHasACaretAtPosition();
    testTypingReplacesTheSelection();
    testDeletesRemoveWholeCharacters();
    testArrowsMoveAndExtend();
    testOtherKeysStayTheHosts();
    testWordsAndParagraphs();
  }
  puts("EditingTests passed");
  return 0;
}
