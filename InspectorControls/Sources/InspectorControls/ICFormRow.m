/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICFormRow.h"

#import "InspectorTokens.h"

@implementation ICFormRow

- (instancetype)initWithLabel:(NSString *)label {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, ICInspectorRowHeight)])) return nil;
  _titleLabel = [NSTextField labelWithString:label];
  _titleLabel.font = ICInspectorTokens.labelFont;
  _titleLabel.textColor = ICInspectorTokens.labelColor;
  _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
  [self addSubview:_titleLabel];
  self.autoresizingMask = NSViewWidthSizable;
  return self;
}

// One row high wherever it is placed; a host's inspector sizes it by
// constraints and only its width.
- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, ICInspectorRowHeight);
}

- (CGFloat)controlX {
  return ICInspectorLabelColumnWidth(NSWidth(self.bounds), 180);
}

- (CGFloat)controlWidth {
  return MAX(0, NSWidth(self.bounds) - ICInspectorTrailingInset - self.controlX);
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self placeParts];
}

// Constraints set a frame without setFrameSize:, as Final Cut Pro's inspector
// does, so the parts are placed in every layout pass too.
- (void)layout {
  [super layout];
  [self placeParts];
}

- (void)placeParts {
  _titleLabel.frame = NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY,
                                 MAX(0, self.controlX - ICInspectorLabelInset - 6), ICInspectorTextHeight);
  [self layOutControls];
}

- (void)layOutControls {
}

@end
