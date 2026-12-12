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
  return self;
}

- (CGFloat)controlX {
  return ICInspectorLabelColumnWidth(NSWidth(self.bounds), 180);
}

- (CGFloat)controlWidth {
  return MAX(0, NSWidth(self.bounds) - ICInspectorTrailingInset - self.controlX);
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  _titleLabel.frame = NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY,
                                 MAX(0, self.controlX - ICInspectorLabelInset - 6), ICInspectorTextHeight);
  [self layOutControls];
}

- (void)layOutControls {
}

@end
