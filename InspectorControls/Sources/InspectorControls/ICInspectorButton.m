/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICInspectorButton.h"

#import "InspectorTokens.h"

NSButton *ICMakeInspectorButton(NSImage *image, NSString *title, id target, SEL action) {
  NSButton *button = image ? [NSButton buttonWithImage:image target:target action:action]
                           : [NSButton buttonWithTitle:title ?: @"" target:target action:action];
  button.bezelStyle = NSBezelStylePush;
  button.controlSize = NSControlSizeSmall;
  [button setButtonType:NSButtonTypePushOnPushOff];
  button.bezelColor = ICInspectorTokens.accentMatchingHost;
  return button;
}
