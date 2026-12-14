/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICPanelRow.h"

#import "ICInspectorButton.h"
#import "InspectorTokens.h"

static const CGFloat ICPanelButtonWidth = 30;

@implementation ICPanelRow

- (instancetype)initWithLabel:(NSString *)label symbolName:(NSString *)symbolName panelSize:(NSSize)size {
  if (!(self = [super initWithLabel:label])) return nil;
  NSImage *symbol = [NSImage imageWithSystemSymbolName:symbolName accessibilityDescription:label];
  _button = ICMakeInspectorButton(symbol ?: [NSImage new], nil, self, @selector(buttonPressed:));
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

// Ending on the inspector's value edge, as the host's values and the Font
// row's chevron do.
- (void)layOutControls {
  CGFloat end = MAX(self.controlX + ICPanelButtonWidth, ICInspectorValueEdge(NSWidth(self.bounds)));
  _button.frame = NSMakeRect(end - ICPanelButtonWidth, (ICInspectorRowHeight - ICInspectorButtonHeight) / 2, ICPanelButtonWidth,
                             ICInspectorButtonHeight);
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
