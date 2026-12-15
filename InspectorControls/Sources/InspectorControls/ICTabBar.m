/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICTabBar.h"

#import "InspectorTokens.h"

NSString *const ICTabBarFallbackSymbol = @"slider.horizontal.3";

@implementation ICTabBar {
  NSMutableArray<NSButton *> *_tabs;
  NSView *_rule;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  _tabs = [NSMutableArray array];
  _rule = [[NSView alloc] initWithFrame:NSZeroRect];
  _rule.wantsLayer = YES;
  _rule.layer.backgroundColor = [NSColor colorWithWhite:1 alpha:0.12].CGColor;
  [self addSubview:_rule];
  return self;
}

- (NSArray<NSButton *> *)tabs {
  return [_tabs copy];
}

- (void)setTitles:(NSArray<NSString *> *)titles symbols:(NSArray<NSString *> *)symbols {
  for (NSButton *tab in _tabs) [tab removeFromSuperview];
  [_tabs removeAllObjects];
  NSImageSymbolConfiguration *size = [NSImageSymbolConfiguration configurationWithPointSize:15 weight:NSFontWeightRegular];
  [titles enumerateObjectsUsingBlock:^(NSString *title, NSUInteger i, BOOL *__unused stop) {
    NSString *symbol = i < symbols.count ? symbols[i] : ICTabBarFallbackSymbol;
    NSImage *image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:title]
                         ?: [NSImage imageWithSystemSymbolName:ICTabBarFallbackSymbol accessibilityDescription:title];
    NSButton *tab = [NSButton buttonWithTitle:title image:[image imageWithSymbolConfiguration:size] ?: [NSImage new] target:self action:@selector(picked:)];
    tab.bordered = NO;
    tab.imagePosition = NSImageAbove;
    tab.font = ICInspectorTokens.captionFont;
    tab.tag = (NSInteger)i;
    [self addSubview:tab];
    [_tabs addObject:tab];
  }];
  _selectedIndex = 0;
  [self showSelection];
  self.needsLayout = YES;
}

- (void)setSelectedIndex:(NSUInteger)selectedIndex {
  _selectedIndex = selectedIndex < _tabs.count ? selectedIndex : 0;
  [self showSelection];
}

- (void)showSelection {
  [_tabs enumerateObjectsUsingBlock:^(NSButton *tab, NSUInteger i, BOOL *__unused stop) {
    NSColor *tint = i == self->_selectedIndex ? ICInspectorTokens.accentMatchingHost : ICInspectorTokens.labelColor;
    tab.contentTintColor = tint;
    tab.attributedTitle = [[NSAttributedString alloc] initWithString:tab.title
                                                          attributes:@{NSFontAttributeName : ICInspectorTokens.captionFont,
                                                                       NSForegroundColorAttributeName : tint}];
  }];
}

- (void)picked:(NSButton *)tab {
  NSUInteger index = (NSUInteger)tab.tag;
  if (index == _selectedIndex) return;
  self.selectedIndex = index;
  if (self.onSelect) self.onSelect(index);
}

- (void)layout {
  [super layout];
  NSRect bounds = self.bounds;
  _rule.frame = NSMakeRect(0, NSHeight(bounds) - 1, NSWidth(bounds), 1);
  CGFloat width = _tabs.count ? NSWidth(bounds) / _tabs.count : 0;
  [_tabs enumerateObjectsUsingBlock:^(NSButton *tab, NSUInteger i, BOOL *__unused stop) {
    tab.frame = NSMakeRect(i * width, 2, width, NSHeight(bounds) - 4);
  }];
}

@end
