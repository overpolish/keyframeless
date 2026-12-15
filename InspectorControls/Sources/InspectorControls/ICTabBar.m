/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICTabBar.h"

#import "InspectorTokens.h"

NSString *const ICTabBarFallbackSymbol = @"slider.horizontal.3";

// The selected tab's fill sits this far inside the bar and the tab's share.
static const CGFloat ICTabBarInset = 4, ICTabBarFillRadius = 8;

@implementation ICTabBar {
  NSMutableArray<NSButton *> *_tabs;
  NSView *_fill;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  _tabs = [NSMutableArray array];
  _fill = [[NSView alloc] initWithFrame:NSZeroRect];
  _fill.wantsLayer = YES;
  _fill.layer.cornerRadius = ICTabBarFillRadius;
  [self addSubview:_fill];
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

// The selected tab shows on the accent's fill, as a selected segment does,
// in white; the rest in the label colour.
- (void)showSelection {
  _fill.hidden = !_tabs.count;
  _fill.layer.backgroundColor = ICInspectorTokens.accentMatchingHost.CGColor;
  [_tabs enumerateObjectsUsingBlock:^(NSButton *tab, NSUInteger i, BOOL *__unused stop) {
    NSColor *tint = i == self->_selectedIndex ? NSColor.whiteColor : ICInspectorTokens.labelColor;
    tab.contentTintColor = tint;
    tab.attributedTitle = [[NSAttributedString alloc] initWithString:tab.title
                                                          attributes:@{NSFontAttributeName : ICInspectorTokens.captionFont,
                                                                       NSForegroundColorAttributeName : tint}];
  }];
  self.needsLayout = YES;
}

- (void)picked:(NSButton *)tab {
  NSUInteger index = (NSUInteger)tab.tag;
  if (index == _selectedIndex) return;
  self.selectedIndex = index;
  if (self.onSelect) self.onSelect(index);
}

// Each tab's symbol and title keep their own height, centred in the bar, so
// the space above them matches the space below.
- (void)layout {
  [super layout];
  NSRect bounds = self.bounds;
  CGFloat width = _tabs.count ? NSWidth(bounds) / _tabs.count : 0;
  [_tabs enumerateObjectsUsingBlock:^(NSButton *tab, NSUInteger i, BOOL *__unused stop) {
    CGFloat height = MIN(tab.fittingSize.height, NSHeight(bounds));
    tab.frame = NSMakeRect(i * width, round((NSHeight(bounds) - height) / 2), width, height);
  }];
  _fill.frame = NSInsetRect(NSMakeRect(_selectedIndex * width, 0, width, NSHeight(bounds)), ICTabBarInset, ICTabBarInset);
}

@end
