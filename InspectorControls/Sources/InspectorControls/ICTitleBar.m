/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICTitleBar.h"

#import "InspectorTokens.h"

// Room between the label, the accessory and the button.
static const CGFloat ICTitleBarSpacing = 10;

@implementation ICTitleBar {
  NSView *_accessory;
  NSButton *_button;
}

+ (NSButton *)buttonWithTitle:(NSString *)title target:(id)target action:(SEL)action {
  NSButton *button = [NSButton buttonWithTitle:title target:target action:action];
  button.controlSize = NSControlSizeSmall;
  button.bezelStyle = NSBezelStyleRounded;
  button.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
  [button sizeToFit];
  return button;
}

- (instancetype)initWithTitle:(NSString *)title accessory:(NSView *)accessory button:(NSButton *)button {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, ICInspectorRowHeight)])) return nil;
  _titleLabel = [NSTextField labelWithString:title];
  _titleLabel.font = ICInspectorTokens.labelFont;
  _titleLabel.textColor = ICInspectorTokens.labelColor;
  [_titleLabel sizeToFit];
  [self addSubview:_titleLabel];
  _accessory = accessory;
  _button = button;
  if (accessory) [self addSubview:accessory];
  if (button) [self addSubview:button];
  [self layOut];
  return self;
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self layOut];
}

- (void)layOut {
  CGFloat middle = ICInspectorLabelY + ICInspectorTextHeight / 2, width = NSWidth(self.bounds);
  NSRect title = _titleLabel.frame;
  _titleLabel.frame = NSMakeRect(ICInspectorLabelInset, round(middle - NSHeight(title) / 2), NSWidth(title), NSHeight(title));
  CGFloat trailing = width - ICInspectorTrailingInset;
  if (_button) {
    NSRect frame = _button.frame;
    _button.frame = NSMakeRect(trailing - NSWidth(frame), round(middle - NSHeight(frame) / 2), NSWidth(frame),
                               NSHeight(frame));
    trailing = NSMinX(_button.frame) - ICInspectorTrailingInset;
  }
  if (_accessory) {
    CGFloat x = NSMaxX(_titleLabel.frame) + ICTitleBarSpacing, height = NSHeight(_accessory.frame);
    _accessory.frame = NSMakeRect(x, round(middle - height / 2), MAX(trailing - x, 0), height);
  }
}

@end
