/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICToggleRow.h"

#import "ICInspectorButton.h"
#import "ICInspectorRow.h"
#import "InspectorTokens.h"

// Even buttons, wide enough for a short word, a little apart.
static const CGFloat ICToggleButtonWidth = 44, ICToggleButtonGap = 4;

@implementation ICToggleRow

- (instancetype)initWithLabel:(NSString *)label titles:(NSArray<NSString *> *)titles {
  NSParameterAssert(titles.count > 0);
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, ICInspectorRowHeight)])) return nil;
  self.autoresizingMask = NSViewWidthSizable;
  _titleLabel = [ICMenuTextField labelWithString:label];
  _titleLabel.font = ICInspectorTokens.labelFont;
  _titleLabel.textColor = ICInspectorTokens.labelColor;
  [self addSubview:_titleLabel];
  NSMutableArray<NSButton *> *buttons = [NSMutableArray array];
  for (NSString *title in titles) {
    NSButton *button = ICMakeInspectorButton(nil, title, self, @selector(flipped:));
    button.tag = (NSInteger)buttons.count;
    [self addSubview:button];
    [buttons addObject:button];
  }
  _buttons = [buttons copy];
  _enabled = YES;
  return self;
}

- (BOOL)isOnAtIndex:(NSUInteger)index {
  return index < _buttons.count && _buttons[index].state == NSControlStateValueOn;
}

- (void)setOn:(BOOL)on atIndex:(NSUInteger)index {
  if (index < _buttons.count) _buttons[index].state = on ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)setEnabled:(BOOL)enabled {
  _enabled = enabled;
  for (NSButton *button in _buttons) button.enabled = enabled;
  _titleLabel.textColor = enabled ? ICInspectorTokens.labelColor : ICInspectorTokens.disabledTextColor;
}

- (void)flipped:(NSButton *)button {
  if (self.onToggle) self.onToggle((NSUInteger)button.tag, button.state == NSControlStateValueOn);
}

- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, ICInspectorRowHeight);
}

// The label column of ICInspectorRow, then the buttons, the last ending on
// the value edge, as the host's values do.
- (void)layout {
  [super layout];
  CGFloat width = NSWidth(self.bounds);
  CGFloat span = _buttons.count * ICToggleButtonWidth + (_buttons.count - 1) * ICToggleButtonGap;
  CGFloat labelWidth = ICInspectorLabelColumnWidth(width, span);
  _titleLabel.frame = NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY, MAX(0, labelWidth - 27), ICInspectorTextHeight);
  CGFloat x = MAX(labelWidth, ICInspectorValueEdge(width) - span);
  for (NSButton *button in _buttons) {
    button.frame = NSMakeRect(x, (ICInspectorRowHeight - ICInspectorButtonHeight) / 2, ICToggleButtonWidth,
                              ICInspectorButtonHeight);
    x += ICToggleButtonWidth + ICToggleButtonGap;
  }
}

@end
