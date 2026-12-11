/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#import "ICChoiceRow.h"

#import "ICInspectorRow.h"
#import "InspectorTokens.h"

static const CGFloat ICChoiceGroupGap = 12;

@implementation ICChoice
- (instancetype)initWithSymbolName:(NSString *)symbolName label:(NSString *)label {
  if ((self = [super init])) {
    _symbolName = [symbolName copy];
    _label = [label copy];
  }
  return self;
}
@end

@implementation ICChoiceRow

- (instancetype)initWithLabel:(NSString *)label groups:(NSArray<NSArray<ICChoice *> *> *)groups {
  NSParameterAssert(groups.count > 0);
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, ICInspectorRowHeight)])) return nil;
  self.autoresizingMask = NSViewWidthSizable;
  _titleLabel = [ICMenuTextField labelWithString:label];
  _titleLabel.font = ICInspectorTokens.labelFont;
  _titleLabel.textColor = ICInspectorTokens.labelColor;
  [self addSubview:_titleLabel];
  NSMutableArray<NSSegmentedControl *> *controls = [NSMutableArray array];
  for (NSArray<ICChoice *> *choices in groups) {
    NSMutableArray<NSImage *> *images = [NSMutableArray array];
    for (ICChoice *choice in choices)
      [images addObject:[NSImage imageWithSystemSymbolName:choice.symbolName accessibilityDescription:choice.label]
                            ?: [NSImage new]];
    NSSegmentedControl *control = [NSSegmentedControl segmentedControlWithImages:images
                                                                    trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                          target:self
                                                                          action:@selector(chose:)];
    control.segmentStyle = NSSegmentStyleSeparated;
    control.controlSize = NSControlSizeSmall;
    // The host's accent rather than the system's, as the host's own inspector
    // marks its choices, whatever accent the user picked for macOS.
    control.selectedSegmentBezelColor = ICInspectorTokens.selectedSegmentBezelColor;
    for (NSUInteger i = 0; i < choices.count; ++i) {
      [control setToolTip:choices[i].label forSegment:(NSInteger)i];
      [control setLabel:@"" forSegment:(NSInteger)i];
    }
    control.tag = (NSInteger)controls.count;
    [control sizeToFit];
    [self addSubview:control];
    [controls addObject:control];
  }
  _groups = [controls copy];
  _enabled = YES;
  return self;
}

- (NSInteger)selectedIndexInGroup:(NSUInteger)group {
  return group < self.groups.count ? self.groups[group].selectedSegment : -1;
}

- (void)selectIndex:(NSInteger)index inGroup:(NSUInteger)group {
  if (group >= self.groups.count) return;
  NSSegmentedControl *control = self.groups[group];
  control.selectedSegment = index >= 0 && index < control.segmentCount ? index : -1;
}

- (void)setEnabled:(BOOL)enabled {
  _enabled = enabled;
  for (NSSegmentedControl *control in self.groups) control.enabled = enabled;
  self.titleLabel.textColor = enabled ? ICInspectorTokens.labelColor : ICInspectorTokens.disabledTextColor;
}

- (void)chose:(NSSegmentedControl *)control {
  if (self.onChoice) self.onChoice((NSUInteger)control.tag, control.selectedSegment);
}

- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, ICInspectorRowHeight);
}

// The label column of ICInspectorRow, then the groups from the start of the
// value column, each at its own fitted width.
- (void)layout {
  [super layout];
  CGFloat width = NSWidth(self.bounds);
  CGFloat content = 0;
  for (NSSegmentedControl *control in self.groups) content += NSWidth(control.frame) + ICChoiceGroupGap;
  CGFloat labelWidth = ICInspectorLabelColumnWidth(width, content);
  self.titleLabel.frame =
      NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY, MAX(0, labelWidth - 27), ICInspectorTextHeight);
  CGFloat x = labelWidth;
  for (NSSegmentedControl *control in self.groups) {
    NSSize size = control.frame.size;
    control.frame = NSMakeRect(x, round((ICInspectorRowHeight - size.height) / 2), size.width, size.height);
    x += size.width + ICChoiceGroupGap;
  }
}

@end
