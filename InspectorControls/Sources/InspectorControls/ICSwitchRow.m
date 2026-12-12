/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICSwitchRow.h"

#import "ICListItemHeading.h"

#import "InspectorTokens.h"

@implementation ICSwitchRow

- (instancetype)initWithTitle:(NSString *)title {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, ICInspectorRowHeight)])) return nil;
  _checkbox = [NSButton checkboxWithTitle:title target:self action:@selector(toggled:)];
  _checkbox.font = ICHeadingLabel(@"").font;
  _checkbox.frame = NSMakeRect(ICInspectorLabelInset - 4, 2, 320 - ICInspectorLabelInset, 20);
  _checkbox.autoresizingMask = NSViewWidthSizable;
  [self addSubview:_checkbox];
  return self;
}

- (BOOL)isOn {
  return _checkbox.state == NSControlStateValueOn;
}

- (void)setOn:(BOOL)on {
  _checkbox.state = on ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)toggled:(id)sender {
  if (self.onChange) self.onChange(self.on);
}

@end
