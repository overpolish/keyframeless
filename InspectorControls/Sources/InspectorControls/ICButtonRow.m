/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICButtonRow.h"

@implementation ICButtonRow

- (instancetype)initWithLabel:(NSString *)label title:(NSString *)title {
  if (!(self = [super initWithLabel:label])) return nil;
  _button = [NSButton buttonWithTitle:title target:self action:@selector(pressed:)];
  _button.controlSize = NSControlSizeSmall;
  _button.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
  [self addSubview:_button];
  [self layOutControls];
  return self;
}

- (void)layOutControls {
  [_button sizeToFit];
  _button.frame = NSMakeRect(self.controlX, 1, MIN(MAX(NSWidth(_button.frame), 90), self.controlWidth), 22);
}

- (void)pressed:(id)sender {
  if (self.onPress) self.onPress();
}

@end
