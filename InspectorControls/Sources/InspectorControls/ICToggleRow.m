/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICToggleRow.h"

#import "ICInspectorRow.h"
#import "InspectorTokens.h"

@implementation ICToggleRow {
  // What the switches showed before a click, to tell which one it flipped.
  NSArray<NSNumber *> *_shown;
}

- (instancetype)initWithLabel:(NSString *)label titles:(NSArray<NSString *> *)titles {
  NSParameterAssert(titles.count > 0);
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, ICInspectorRowHeight)])) return nil;
  self.autoresizingMask = NSViewWidthSizable;
  _titleLabel = [ICMenuTextField labelWithString:label];
  _titleLabel.font = ICInspectorTokens.labelFont;
  _titleLabel.textColor = ICInspectorTokens.labelColor;
  [self addSubview:_titleLabel];
  _control = [NSSegmentedControl segmentedControlWithLabels:titles
                                               trackingMode:NSSegmentSwitchTrackingSelectAny
                                                     target:self
                                                     action:@selector(flipped:)];
  _control.segmentStyle = NSSegmentStyleSeparated;
  _control.controlSize = NSControlSizeSmall;
  _control.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
  // The host's accent rather than the system's, as in ICChoiceRow.
  _control.selectedSegmentBezelColor = ICInspectorTokens.selectedSegmentBezelColor;
  // Even segments, wide enough for a short word, read as a pair of switches.
  for (NSInteger i = 0; i < _control.segmentCount; ++i) [_control setWidth:44 forSegment:i];
  [_control sizeToFit];
  [self addSubview:_control];
  _enabled = YES;
  [self rememberShown];
  return self;
}

- (void)rememberShown {
  NSMutableArray<NSNumber *> *shown = [NSMutableArray array];
  for (NSInteger i = 0; i < _control.segmentCount; ++i) [shown addObject:@([_control isSelectedForSegment:i])];
  _shown = shown;
}

- (BOOL)isOnAtIndex:(NSUInteger)index {
  return (NSInteger)index < _control.segmentCount && [_control isSelectedForSegment:(NSInteger)index];
}

- (void)setOn:(BOOL)on atIndex:(NSUInteger)index {
  if ((NSInteger)index >= _control.segmentCount) return;
  [_control setSelected:on forSegment:(NSInteger)index];
  [self rememberShown];
}

- (void)setEnabled:(BOOL)enabled {
  _enabled = enabled;
  _control.enabled = enabled;
  _titleLabel.textColor = enabled ? ICInspectorTokens.labelColor : ICInspectorTokens.disabledTextColor;
}

- (void)flipped:(NSSegmentedControl *)control {
  NSArray<NSNumber *> *before = _shown;
  [self rememberShown];
  for (NSInteger i = 0; i < control.segmentCount; ++i)
    if ((NSUInteger)i < before.count && before[(NSUInteger)i].boolValue != [control isSelectedForSegment:i] && self.onToggle)
      self.onToggle((NSUInteger)i, [control isSelectedForSegment:i]);
}

- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, ICInspectorRowHeight);
}

// The label column of ICInspectorRow, then the switches ending on the value
// edge, as the host's values do.
- (void)layout {
  [super layout];
  CGFloat width = NSWidth(self.bounds);
  NSSize size = _control.frame.size;
  CGFloat labelWidth = ICInspectorLabelColumnWidth(width, size.width);
  _titleLabel.frame = NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY, MAX(0, labelWidth - 27), ICInspectorTextHeight);
  CGFloat x = MAX(labelWidth, ICInspectorValueEdge(width) - size.width);
  _control.frame = NSMakeRect(x, round((ICInspectorRowHeight - size.height) / 2), size.width, size.height);
}

@end
