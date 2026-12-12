/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICListItemHeading.h"

#import "InspectorTokens.h"

NSTextField *ICHeadingLabel(NSString *title) {
  NSTextField *heading = [NSTextField labelWithString:title];
  heading.font = [NSFont boldSystemFontOfSize:NSFont.smallSystemFontSize];
  heading.textColor = ICInspectorTokens.labelColor;
  return heading;
}

static NSButton *ICSymbolButton(NSString *symbol, NSString *label, id target, SEL action) {
  NSButton *button = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:label]
                                        target:target
                                        action:action];
  button.bordered = NO;
  button.toolTip = label;
  button.frame = NSMakeRect(0, 2, 22, 20);
  button.autoresizingMask = NSViewMinXMargin;
  return button;
}

@implementation ICListItemHeading

- (instancetype)initWithTitle:(NSString *)title canMoveForward:(BOOL)forward canMoveBack:(BOOL)back {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, ICInspectorRowHeight)])) return nil;
  NSTextField *heading = ICHeadingLabel(title);
  heading.frame = NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY, 160, ICInspectorTextHeight);
  [self addSubview:heading];
  _removeButton = ICSymbolButton(@"minus.circle", @"Remove", self, @selector(remove:));
  _backButton = ICSymbolButton(@"chevron.down", @"Move Back", self, @selector(back:));
  _forwardButton = ICSymbolButton(@"chevron.up", @"Move Forward", self, @selector(forward:));
  _forwardButton.enabled = forward;
  _backButton.enabled = back;
  CGFloat x = 320 - ICInspectorTrailingInset;
  for (NSButton *button in @[ _removeButton, _backButton, _forwardButton ]) {
    x -= NSWidth(button.frame) + 2;
    button.frameOrigin = NSMakePoint(x, 2);
    [self addSubview:button];
  }
  return self;
}

- (void)forward:(id)sender {
  if (self.onMove) self.onMove(YES);
}

- (void)back:(id)sender {
  if (self.onMove) self.onMove(NO);
}

- (void)remove:(id)sender {
  if (self.onRemove) self.onRemove();
}

@end
