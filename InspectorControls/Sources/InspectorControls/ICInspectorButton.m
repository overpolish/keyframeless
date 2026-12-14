/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICInspectorButton.h"

#import "InspectorTokens.h"

@implementation ICInspectorButton

- (void)showState {
  self.bezelColor = self.state == NSControlStateValueOn ? ICInspectorTokens.accentMatchingHost : nil;
}

- (void)setState:(NSControlStateValue)state {
  [super setState:state];
  [self showState];
}

// A click flips the state through the cell, not setState:, before sending
// the action.
- (BOOL)sendAction:(SEL)action to:(id)target {
  [self showState];
  return [super sendAction:action to:target];
}

@end

NSButton *ICMakeInspectorButton(NSImage *image, NSString *title, id target, SEL action) {
  ICInspectorButton *button = [[ICInspectorButton alloc] initWithFrame:NSZeroRect];
  if (image) {
    button.image = image;
    button.imagePosition = NSImageOnly;
  } else {
    button.title = title ?: @"";
  }
  button.target = target;
  button.action = action;
  button.bezelStyle = NSBezelStylePush;
  button.controlSize = NSControlSizeSmall;
  [button setButtonType:NSButtonTypePushOnPushOff];
  [button showState];
  return button;
}
