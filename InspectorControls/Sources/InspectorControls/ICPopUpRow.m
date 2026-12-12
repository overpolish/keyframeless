/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICPopUpRow.h"

#import "ICPopUpButton.h"

@implementation ICPopUpRow {
  NSArray<NSString *> *_items;
}

- (instancetype)initWithLabel:(NSString *)label items:(NSArray<NSString *> *)items {
  if (!(self = [super initWithLabel:label])) return nil;
  _items = [items copy];
  _popUp = [[ICPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
  [_popUp addItemsWithTitles:_items];
  _popUp.target = self;
  _popUp.action = @selector(picked:);
  [self addSubview:_popUp];
  [self layOutControls];
  return self;
}

- (void)layOutControls {
  _popUp.frame = NSMakeRect(self.controlX, 1, MIN(160, self.controlWidth), 22);
}

- (NSString *)selection {
  return _popUp.titleOfSelectedItem ?: @"";
}

- (void)setSelection:(NSString *)selection {
  [_popUp removeAllItems];
  [_popUp addItemsWithTitles:_items];
  if (![_items containsObject:selection]) [_popUp addItemWithTitle:selection];
  [_popUp selectItemWithTitle:selection];
}

- (void)picked:(id)sender {
  if (self.onChange) self.onChange(self.selection);
}

@end
