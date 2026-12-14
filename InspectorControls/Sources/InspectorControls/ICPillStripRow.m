/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICPillStripRow.h"

#import "ICInspectorButton.h"
#import "ICInspectorRow.h"
#import "InspectorTokens.h"

static const CGFloat ICPillGap = 4, ICPillMinimumWidth = 30, ICPillPadding = 6;

@interface ICPillStripView : NSView
@end

@implementation ICPillStripView
- (BOOL)isFlipped {
  return YES;
}
@end

@implementation ICPillStripRow {
  ICPillStripView *_strip;
}

- (instancetype)initWithLabel:(NSString *)label {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, ICInspectorRowHeight)])) return nil;
  self.autoresizingMask = NSViewWidthSizable;
  _titleLabel = [ICMenuTextField labelWithString:label];
  _titleLabel.font = ICInspectorTokens.labelFont;
  _titleLabel.textColor = ICInspectorTokens.labelColor;
  [self addSubview:_titleLabel];
  _scrollView = [[ICFadingScrollView alloc] initWithFrame:NSZeroRect];
  _scrollView.horizontal = YES;
  _strip = [[ICPillStripView alloc] initWithFrame:NSZeroRect];
  _scrollView.documentView = _strip;
  [self addSubview:_scrollView];
  _titles = @[];
  _pills = @[];
  _selectedIndex = -1;
  _enabled = YES;
  return self;
}

- (void)setTitles:(NSArray<NSString *> *)titles {
  if ([titles isEqualToArray:_titles]) return;
  _titles = [titles copy];
  for (NSButton *pill in _pills) [pill removeFromSuperview];
  NSMutableArray<NSButton *> *pills = [NSMutableArray array];
  CGFloat x = 0;
  for (NSString *title in _titles) {
    NSButton *pill = ICMakeInspectorButton(nil, title, self, @selector(picked:));
    [pill sizeToFit];
    CGFloat width = MAX(ICPillMinimumWidth, NSWidth(pill.frame) + ICPillPadding);
    pill.frame = NSMakeRect(x, (ICInspectorRowHeight - ICInspectorButtonHeight) / 2, width, ICInspectorButtonHeight);
    pill.tag = (NSInteger)pills.count;
    pill.enabled = _enabled;
    [_strip addSubview:pill];
    [pills addObject:pill];
    x += width + ICPillGap;
  }
  _pills = [pills copy];
  [_strip setFrameSize:NSMakeSize(MAX(0, x - ICPillGap), ICInspectorRowHeight)];
  if (_selectedIndex >= (NSInteger)_pills.count) _selectedIndex = -1;
  [self showSelection];
  [_scrollView reflectScrolledClipView:_scrollView.contentView];
  self.needsLayout = YES;
}

- (void)setSelectedIndex:(NSInteger)selectedIndex {
  if (selectedIndex < -1 || selectedIndex >= (NSInteger)_pills.count) selectedIndex = -1;
  BOOL changed = selectedIndex != _selectedIndex;
  _selectedIndex = selectedIndex;
  [self showSelection];
  if (changed && selectedIndex >= 0) [_strip scrollRectToVisible:NSInsetRect(_pills[(NSUInteger)selectedIndex].frame, -ICPillGap, 0)];
}

- (void)showSelection {
  for (NSButton *pill in _pills) pill.state = pill.tag == _selectedIndex ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)setEnabled:(BOOL)enabled {
  _enabled = enabled;
  for (NSButton *pill in _pills) pill.enabled = enabled;
  _titleLabel.textColor = enabled ? ICInspectorTokens.labelColor : ICInspectorTokens.disabledTextColor;
}

// A click flips a push-on-push-off button, even the lit one, so the strip
// shows its own choice again before reporting it.
- (void)picked:(NSButton *)pill {
  self.selectedIndex = pill.tag;
  if (self.onPick) self.onPick((NSUInteger)pill.tag);
}

- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, ICInspectorRowHeight);
}

// The label column of ICInspectorRow and the pills ending on the value edge,
// running back to the value column, past which they scroll.
- (void)layout {
  [super layout];
  CGFloat width = NSWidth(self.bounds);
  CGFloat labelWidth = ICInspectorLabelColumnWidth(width, 120), edge = ICInspectorValueEdge(width);
  _titleLabel.frame = NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY, MAX(0, labelWidth - 27), ICInspectorTextHeight);
  CGFloat shown = MIN(NSWidth(_strip.frame), MAX(0, edge - labelWidth));
  _scrollView.frame = NSMakeRect(edge - shown, 0, shown, ICInspectorRowHeight);
  [_strip setFrameSize:NSMakeSize(NSWidth(_strip.frame), ICInspectorRowHeight)];
  [_scrollView reflectScrolledClipView:_scrollView.contentView];
}

@end
