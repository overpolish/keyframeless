/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICSearchField.h"

#import "ICValueFieldEditor.h"

@implementation ICSearchField

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  self.focusRingType = NSFocusRingTypeNone;
  self.controlSize = NSControlSizeSmall;
  self.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
  return self;
}

// AppKit can restyle the field editor after it takes focus, so the accent is
// applied again on the next turn, as the value fields do.
- (BOOL)becomeFirstResponder {
  if (![super becomeFirstResponder]) return NO;
  ICStyleFieldEditorAccent(self.currentEditor);
  __weak ICSearchField *weakSelf = self;
  dispatch_async(dispatch_get_main_queue(), ^{
    ICStyleFieldEditorAccent(weakSelf.currentEditor);
  });
  return YES;
}

- (BOOL)performKeyEquivalent:(NSEvent *)event {
  if (ICHandleEditMenuKeyEquivalent(self.currentEditor, event)) return YES;
  return [super performKeyEquivalent:event];
}

@end
