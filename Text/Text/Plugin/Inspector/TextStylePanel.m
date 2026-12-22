/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStylePanel_Private.h"

#import "TextExposure.h"

static const CGFloat TextStyleHeadingHeight = 24, TextStyleEmptyHeight = 120;
// The controls' width, the same with the tab column beside them or without.
static const CGFloat TextStyleContentWidth = 320;

@implementation TextStyleGroupView
- (instancetype)initWithFrame:(NSRect)frame {
  if ((self = [super initWithFrame:frame])) _entries = [NSMutableArray array];
  return self;
}

- (BOOL)isFlipped {
  return YES;
}
@end

@implementation TextStylePanel {
  NSScrollView *_scroll;
  NSMutableArray<TextStyleGroupView *> *_groupViews;
  NSMutableArray<NSString *> *_titles;
  // The controls shown, to rebuild only when they change.
  NSString *_shown;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  _scroll = [[NSScrollView alloc] initWithFrame:self.bounds];
  _scroll.drawsBackground = NO;
  _scroll.hasVerticalScroller = YES;
  _scroll.autohidesScrollers = YES;
  [self addSubview:_scroll];
  _groupViews = [NSMutableArray array];
  _titles = [NSMutableArray array];
  _rowViews = [NSMutableArray array];
  _bindings = [NSMutableArray array];
  _keyframes = [NSMutableArray array];
  return self;
}

- (NSArray<NSView *> *)rows {
  return [_rowViews copy];
}

- (NSArray<ICKeyframeControls *> *)keyframeControls {
  return [_keyframes valueForKey:@"controls"];
}

// Each layer's offered controls by name, with the layer's title and symbol,
// so a change of template or of what it offers rebuilds the rows.
static NSString *TextStyleShape(NSArray<TextExposedGroup *> *groups) {
  NSMutableString *shape = [NSMutableString string];
  for (TextExposedGroup *group in groups) {
    [shape appendFormat:@"%lu:%@:%@", (unsigned long)group.layerIndex, group.title, group.symbol ?: @""];
    for (SSParameter *parameter in group.parameters) [shape appendFormat:@",%@/%ld", parameter.name, (long)parameter.kind];
    [shape appendString:@";"];
  }
  return shape;
}

- (void)showLook:(TextLook *)look {
  _look = look;
  NSArray<TextExposedGroup *> *groups = TextStyleGroups(look);
  NSString *shape = TextStyleShape(groups);
  if (![shape isEqualToString:_shown ?: @"-"]) {
    _shown = shape;
    [self buildGroups:groups];
  }
  for (TextStyleBinding *binding in _bindings) [self showValueOf:binding];
}

- (void)buildGroups:(NSArray<TextExposedGroup *> *)groups {
  for (NSView *view in _groupViews) [view removeFromSuperview];
  [_groupViews removeAllObjects];
  [_titles removeAllObjects];
  [_rowViews removeAllObjects];
  [_bindings removeAllObjects];
  [_keyframes removeAllObjects];
  [_tabBar removeFromSuperview];
  _tabBar = nil;
  _placeholder = nil;
  CGFloat width = TextStyleContentWidth;
  for (TextExposedGroup *group in groups) {
    TextStyleGroupView *view = [self groupViewWithWidth:width];
    [_titles addObject:group.title];
    // Beside a column of tabs the rows start as close to it as its tabs start
    // to the panel's edge, the first centred on the first tab, which sits
    // right under the header.
    BOOL tabbed = groups.count > 1;
    view.inset = tabbed ? ICTabBarSideInset : TextStylePanelInset;
    // An inspector row's label sits a point above its middle, so the row starts
    // a point lower for the two titles to share a line.
    view.top = tabbed ? (ICTabBarRowHeight - ICInspectorRowHeight) / 2 + 1 : TextStylePanelMargin;
    if (groups.count == 1) {
      NSTextField *heading = ICHeadingLabel(group.title);
      heading.frame = NSMakeRect(TextStylePanelInset, view.top, width - 2 * TextStylePanelInset, TextStyleHeadingHeight);
      [view addSubview:heading];
      _placeholder = heading;
      view.top += TextStyleHeadingHeight;
    }
    for (SSParameter *parameter in group.parameters)
      [self addControl:parameter layer:group.layerIndex rows:[self rowsFor:parameter layer:group.layerIndex] inView:view];
    [self stackGroup:view animated:NO];
  }
  if (groups.count > 1) {
    _tabBar = [[ICTabBar alloc] initWithFrame:NSZeroRect];
    _tabBar.vertical = YES;
    NSMutableArray<NSString *> *symbols = [NSMutableArray array];
    for (TextExposedGroup *group in groups) [symbols addObject:group.symbol ?: ICTabBarFallbackSymbol];
    [_tabBar setTitles:_titles symbols:symbols];
    __weak TextStylePanel *weakSelf = self;
    _tabBar.onSelect = ^(NSUInteger index) {
      TextStylePanel *panel = weakSelf;
      if (!panel || index >= panel->_titles.count) return;
      panel->_selectedGroup = panel->_titles[index];
      [panel showSelectedGroup];
      if (panel.onSelectGroup) panel.onSelectGroup(panel->_selectedGroup);
    };
    [self addSubview:_tabBar];
  }
  [self showKeyframeStates];
  [self showSelectedGroup];
}

- (simd_float4)valueOfParameter:(SSParameter *)parameter layer:(NSUInteger)layerIndex {
  if (layerIndex == TextStyleTextGroup) return (simd_float4){(float)self.textSize, 0, 0, 0};
  return layerIndex < self.look.layers.count ? [self.look.layers[layerIndex] valueForParameter:parameter] : (simd_float4){0, 0, 0, 0};
}

- (void)showTextSize:(double)size {
  if (size == self.textSize) return;
  self.textSize = size;
  for (TextStyleBinding *binding in self.bindings)
    if (binding.layerIndex == TextStyleTextGroup) [self showValueOf:binding];
}

- (void)showClipFrom:(double)start to:(double)end {
  if (start == self.clipStart && end == self.clipEnd) return;
  self.clipStart = start;
  self.clipEnd = end;
  [self showKeyframeStates];
}

- (NSArray<KFTimingStrip *> *)timingStrips {
  return [_keyframes valueForKey:@"strip"];
}

- (void)showKeyframes:(NSDictionary<NSString *, NSArray<KFKeypose *> *> *)keyframes at:(double)playhead frame:(double)frame {
  if ([keyframes isEqualToDictionary:self.keyframeLists ?: @{}] && playhead == self.playhead && frame == self.frameSeconds) return;
  self.keyframeLists = keyframes;
  self.playhead = playhead;
  self.frameSeconds = frame;
  [self showKeyframeStates];
}

- (TextStyleGroupView *)groupViewWithWidth:(CGFloat)width {
  TextStyleGroupView *view = [[TextStyleGroupView alloc] initWithFrame:NSMakeRect(0, 0, width, TextStyleEmptyHeight)];
  [_groupViews addObject:view];
  return view;
}

- (void)setSelectedGroup:(NSString *)selectedGroup {
  _selectedGroup = [selectedGroup copy];
  [self showSelectedGroup];
}

- (void)showSelectedGroup {
  NSUInteger index = _selectedGroup ? [_titles indexOfObject:_selectedGroup] : NSNotFound;
  if (index == NSNotFound) index = 0;
  _tabBar.selectedIndex = index;
  _scroll.documentView = index < _groupViews.count ? _groupViews[index] : nil;
  [_scroll.contentView scrollToPoint:NSZeroPoint];
  [self layOut];
  [self reportSizeAnimated:YES];
}

// The tab shown: its controls, never shorter than the tab column beside
// them, and the column's width, so the panel follows each tab's height while
// the tabs stay where they are.
- (NSSize)preferredSize {
  NSUInteger index = _tabBar ? _tabBar.selectedIndex : 0;
  CGFloat content = index < _groupViews.count ? NSHeight(_groupViews[index].frame) : TextStyleEmptyHeight;
  CGFloat height = MAX(content, _tabBar ? _tabBar.verticalHeight : 0);
  return NSMakeSize(TextStyleContentWidth + (_tabBar ? ICTabBarSidebarWidth : 0), MIN(height, TextStylePanelMostHeight));
}

- (void)reportSizeAnimated:(BOOL)animated {
  if (self.onPreferredSize) self.onPreferredSize(self.preferredSize, animated);
}

- (void)setFrame:(NSRect)frame {
  [super setFrame:frame];
  [self layOut];
}

- (void)layOut {
  NSRect bounds = self.bounds;
  CGFloat column = _tabBar ? ICTabBarSidebarWidth : 0;
  _tabBar.frame = NSMakeRect(0, 0, column, NSHeight(bounds));
  _scroll.frame = NSMakeRect(column, 0, MAX(0, NSWidth(bounds) - column), NSHeight(bounds));
}

@end
