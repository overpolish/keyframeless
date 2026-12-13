/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICPanelRow.h"

#import "InspectorTokens.h"

static const CGFloat ICPanelButtonWidth = 30;

@implementation ICPanelRow

- (instancetype)initWithLabel:(NSString *)label symbolName:(NSString *)symbolName panelSize:(NSSize)size {
  if (!(self = [super initWithLabel:label])) return nil;
  NSImage *symbol = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:label];
  _button = [NSButton buttonWithImage:symbol ?: [NSImage new] target:self action:@selector(buttonPressed:)];
  _button.bezelStyle = NSBezelStylePush;
  _button.controlSize = NSControlSizeSmall;
  [_button setButtonType:NSButtonTypePushOnPushOff];
  _button.bezelColor = ICInspectorTokens.accentMatchingHost;
  [self addSubview:_button];
  _panel = [[ICFloatingPanel alloc] initWithSize:size];
  __weak ICPanelRow *weakSelf = self;
  _panel.onClose = ^{
    weakSelf.button.state = NSControlStateValueOff;
  };
  _panel.onMoved = ^(NSPoint topLeft) {
    ICPanelRow *row = weakSelf;
    if (row.onPanelMoved) row.onPanelMoved(topLeft);
  };
  return self;
}

// At the end of the content column, where the Font row's menus end, short of
// the host's keyframe gutter.
- (void)layOutControls {
  CGFloat end = MAX(self.controlX + ICPanelButtonWidth, NSWidth(self.bounds) - ICInspectorHostGutter);
  _button.frame = NSMakeRect(end - ICPanelButtonWidth, (ICInspectorRowHeight - 22) / 2, ICPanelButtonWidth, 22);
}

- (void)buttonPressed:(id)__unused sender {
  [self togglePanel];
}

- (void)togglePanel {
  if (_panel.isShowing) {
    [_panel closePanel];
    return;
  }
  NSWindow *window = self.window;
  if (!window) return;
  if (self.onPanelOpen) self.onPanelOpen(_panel);
  NSRect anchor = [window convertRectToScreen:[self convertRect:self.bounds toView:nil]];
  [_panel showBesideRect:anchor ofWindow:window rememberedTopLeft:self.rememberedTopLeft ? self.rememberedTopLeft() : nil];
  _button.state = NSControlStateValueOn;
}

- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  if (!self.window) [_panel closePanel];
}

@end
