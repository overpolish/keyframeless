/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC_Private.h"

#import "TextParameters.h"

// Editing the text on the picture. Only keys the host passes to a control
// can type: not Escape, ⌘ shortcuts or accents from dead keys
// (docs/host/on-screen-controls.md), so a press away from the text ends
// editing and the inspector's field stays the way to type anything else.
// Each key that changes the text writes Text in its own undo group, so the
// render shows every keystroke as it is typed.
@implementation TextOSC (Editing)

- (BOOL)isEditing {
  @synchronized(self) {
    return self.editing;
  }
}

- (BOOL)isSelecting {
  @synchronized(self) {
    return self.selecting;
  }
}

- (nullable TextLayout *)layoutOfState:(TextState *)state {
  return [state layoutForFrame:[self frameSize]];
}

// A double-click on the box opens editing with the caret where it landed.
// While editing, a press places the caret, extending the selection with
// Shift, a double-click selects a word and a triple-click a paragraph.
- (BOOL)beginEditingPress:(OSCDrag)drag text:(NSString *)text layout:(TextLayout *)layout {
  NSUInteger index = layout ? [layout indexAtPoint:drag.point] : text.length;
  @synchronized(self) {
    self.selecting = NO;
    BOOL opening = !self.editing && drag.handle == OSCHandleBody && drag.clickCount == 2;
    if (!self.editing && !opening) return NO;
    TextSelection selection = TextSelectionClamped(self.selection, text.length);
    if (opening || drag.clickCount == 1)
      selection = drag.modifiers & kFxModifierKey_SHIFT && !opening ? (TextSelection){selection.anchor, index}
                                                                    : TextCaretAt(index);
    else if (drag.clickCount == 2)
      selection = TextSelectionOfRange(TextWordRangeAtIndex(text, index));
    else
      selection = TextSelectionOfRange(TextParagraphRangeAtIndex(text, index));
    self.editing = YES;
    self.selecting = YES;
    self.selection = selection;
  }
  return YES;
}

- (BOOL)extendSelection:(OSCDrag)drag atTime:(CMTime)time {
  TextState *state = [TextState stateFromAPIManager:self.apiManager atTime:time];
  TextLayout *layout = state ? [self layoutOfState:state] : nil;
  if (!layout) return NO;
  NSUInteger index = [layout indexAtPoint:drag.point];
  @synchronized(self) {
    TextSelection selection = TextSelectionClamped(self.selection, state.text.length);
    if (selection.caret == index) return NO;
    self.selection = (TextSelection){selection.anchor, index};
  }
  return YES;
}

// FCP passes a control only presses it claims, so editing claims them all
// and the press that ends it does nothing else.
- (BOOL)capturesPressesAtTime:(CMTime)time {
  return [self isEditing];
}

- (BOOL)pressedOutsideAtTime:(CMTime)time {
  @synchronized(self) {
    if (!self.editing) return NO;
    self.editing = NO;
    self.selecting = NO;
  }
  return YES;
}

// ⌘ and ⌃ keys stay the host's shortcuts. The text is written outside the
// lock: host calls never run while holding it.
- (BOOL)keyDown:(unichar)key modifiers:(FxModifierKeys)modifiers atTime:(CMTime)time {
  if (![self isEditing] || modifiers & (kFxModifierKey_COMMAND | kFxModifierKey_CONTROL)) return NO;
  TextState *state = [TextState stateFromAPIManager:self.apiManager atTime:time];
  if (!state) return NO;
  NSString *text = state.text;
  TextSelection selection;
  @synchronized(self) {
    selection = self.selection;
  }
  TextKeyResult result =
      TextApplyKey(key, (modifiers & kFxModifierKey_SHIFT) != 0, &text, &selection, [self layoutOfState:state]);
  if (result == TextKeyIgnored) return NO;
  if (result == TextKeyEnded) {
    [self pressedOutsideAtTime:time];
    return YES;
  }
  if (result == TextKeyEdited) {
    id<FxParameterSettingAPI_v5> set = [self.apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
    BOOL wrote = [self inUndoGroup:@"Typing"
                              edit:^BOOL {
                                // Accented words follow the edit, so typing
                                // on the picture keeps the clip's accents.
                                NSString *markup = [state.markup markupFollowingEditTo:text].string;
                                return [set setStringParameterValue:markup toParameter:TextParameterString];
                              }];
    if (!wrote) return YES;
  }
  @synchronized(self) {
    self.selection = selection;
  }
  return YES;
}

// A selection shows without a caret, as in a text field; with no text, the
// caret stands at Position.
- (NSUInteger)marks:(OSCMark *)marks capacity:(NSUInteger)capacity atTime:(CMTime)time {
  TextSelection selection;
  @synchronized(self) {
    if (!self.editing) return 0;
    selection = self.selection;
  }
  TextState *state = capacity ? [TextState stateFromAPIManager:self.apiManager atTime:time] : nil;
  if (!state) return 0;
  selection = TextSelectionClamped(selection, state.text.length);
  TextLayout *layout = [self layoutOfState:state];
  NSRange range = TextSelectionRange(selection);
  if (layout && range.length) {
    NSUInteger count = 0;
    for (NSValue *rect in [layout selectionRectsForRange:range]) {
      if (count == capacity) break;
      marks[count++] = (OSCMark){rect.rectValue, OSCMarkSelection};
    }
    return count;
  }
  CGRect caret = layout ? [layout caretRectForIndex:selection.caret]
                        : [TextLayout caretRectForEmptyTextWithStyle:state.style
                                                               frame:[self frameSize]
                                                           placement:state.placement];
  marks[0] = (OSCMark){caret, OSCMarkCaret};
  return 1;
}

- (NSCursor *)cursorForBodyOfPart:(NSInteger)part pressed:(BOOL)pressed {
  return [self isEditing] ? NSCursor.IBeamCursor : [super cursorForBodyOfPart:part pressed:pressed];
}

@end
