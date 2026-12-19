/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStylePanel_Private.h"

#import "TextExposure.h"
#import "TextStyleSlotValue.h"

static const CGFloat TextStylePanelMargin = 8, TextStyleHeadingHeight = 24, TextStyleEmptyHeight = 120;
// The panel's side margin, where its header's title starts.
static const CGFloat TextStylePanelInset = 14;

// A control's keyframe button, and the column it sits in at the right.
static const CGFloat TextStyleKeyframeSize = 16, TextStyleKeyframeColumn = 24;

// An inspector row leaves room on the left for the host's link badges and on
// the right for its keyframe controls, which the panel draws in a column of
// its own, so each row is widened past both: its label starts at the panel's
// margin and its values end at the keyframe column.
static NSRect TextStyleRowFrame(CGFloat width, CGFloat y) {
  CGFloat x = TextStylePanelInset - ICInspectorLabelInset;
  return NSMakeRect(x, y, width - TextStylePanelInset - TextStyleKeyframeColumn - x - ICInspectorValueEdge(0), ICInspectorRowHeight);
}

// One layer's rows, drawn from the top.
@interface TextStyleGroupView : NSView
@end

@implementation TextStyleGroupView
- (BOOL)isFlipped {
  return YES;
}
@end

// A control's keyframe button and the control it keys.
@interface TextStyleDiamond : NSObject
@property(nonatomic) NSUInteger layerIndex;
@property(nonatomic) SSParameter *parameter;
@property(nonatomic, copy) NSString *key;
@property(nonatomic) NSButton *button;
@end

@implementation TextStyleDiamond
@end

@implementation TextStylePanel {
  NSScrollView *_scroll;
  NSMutableArray<TextStyleGroupView *> *_groupViews;
  NSMutableArray<NSString *> *_titles;
  NSMutableArray<TextStyleDiamond *> *_diamonds;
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
  _diamonds = [NSMutableArray array];
  return self;
}

- (NSArray<NSView *> *)rows {
  return [_rowViews copy];
}

- (NSArray<NSButton *> *)keyframeButtons {
  return [_diamonds valueForKey:@"button"];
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
  NSArray<TextExposedGroup *> *groups = TextExposedGroups(look);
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
  [_diamonds removeAllObjects];
  [_tabBar removeFromSuperview];
  _tabBar = nil;
  _placeholder = nil;
  CGFloat width = NSWidth(self.bounds);
  if (!groups.count) {
    TextStyleGroupView *view = [self groupViewWithWidth:width];
    ICEmptyState *empty = [[ICEmptyState alloc] initWithSymbolName:@"paintpalette"];
    empty.message = @"This style has nothing to adjust.";
    empty.frame = NSMakeRect(0, 0, width, TextStyleEmptyHeight);
    [view addSubview:empty];
    _placeholder = empty;
  }
  for (TextExposedGroup *group in groups) {
    TextStyleGroupView *view = [self groupViewWithWidth:width];
    [_titles addObject:group.title];
    CGFloat y = TextStylePanelMargin;
    if (groups.count == 1) {
      NSTextField *heading = ICHeadingLabel(group.title);
      heading.frame = NSMakeRect(TextStylePanelInset, y, width - 2 * TextStylePanelInset, TextStyleHeadingHeight);
      [view addSubview:heading];
      _placeholder = heading;
      y += TextStyleHeadingHeight;
    }
    for (SSParameter *parameter in group.parameters) {
      [self addDiamondFor:parameter layer:group.layerIndex inView:view width:width y:y];
      for (NSView *row in [self rowsFor:parameter layer:group.layerIndex]) {
        row.frame = TextStyleRowFrame(width, y);
        [view addSubview:row];
        y += ICInspectorRowHeight;
      }
    }
    view.frame = NSMakeRect(0, 0, width, y + TextStylePanelMargin);
  }
  if (groups.count > 1) {
    _tabBar = [[ICTabBar alloc] initWithFrame:NSZeroRect];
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
  [self showAnimated];
  [self showSelectedGroup];
  [self reportHeight];
}

// The control's keyframe button, at the right of its first row, in the column
// the rows leave for it, as the inspector keeps keyframe buttons at the right.
- (void)addDiamondFor:(SSParameter *)parameter layer:(NSUInteger)layerIndex inView:(NSView *)view width:(CGFloat)width y:(CGFloat)y {
  TextStyleDiamond *diamond = [[TextStyleDiamond alloc] init];
  diamond.layerIndex = layerIndex;
  diamond.parameter = parameter;
  diamond.key = TextStyleControlKey(layerIndex, parameter.name);
  NSButton *button = [NSButton buttonWithImage:[NSImage new] target:self action:@selector(keyframePressed:)];
  button.bordered = NO;
  button.tag = (NSInteger)_diamonds.count;
  button.toolTip = @"Keyframe";
  CGFloat size = TextStyleKeyframeSize;
  button.frame = NSMakeRect(width - TextStylePanelInset - size, y + (ICInspectorRowHeight - size) / 2, size, size);
  [view addSubview:button];
  diamond.button = button;
  [_diamonds addObject:diamond];
}

// A press reports the control; whether it is keyframed is the host's to say,
// so the button goes back to showing animatedControls, which a press toggles.
- (void)keyframePressed:(NSButton *)button {
  NSUInteger index = (NSUInteger)button.tag;
  if (index < _diamonds.count && self.onKeyframe) self.onKeyframe(_diamonds[index].layerIndex, _diamonds[index].parameter);
  [self showAnimated];
}

- (void)setAnimatedControls:(NSSet<NSString *> *)animatedControls {
  if ([animatedControls isEqualToSet:_animatedControls ?: [NSSet set]]) return;
  _animatedControls = [animatedControls copy];
  [self showAnimated];
}

// A keyframed control's diamond is filled in the host's accent.
- (void)showAnimated {
  NSImageSymbolConfiguration *size = [NSImageSymbolConfiguration configurationWithPointSize:11 weight:NSFontWeightRegular];
  for (TextStyleDiamond *diamond in _diamonds) {
    BOOL animated = [_animatedControls containsObject:diamond.key];
    diamond.button.image = [[NSImage imageWithSystemSymbolName:animated ? @"diamond.fill" : @"diamond" accessibilityDescription:@"Keyframe"]
        imageWithSymbolConfiguration:size];
    diamond.button.contentTintColor = animated ? ICInspectorTokens.accentMatchingHost : ICInspectorTokens.labelColor;
    diamond.button.state = animated ? NSControlStateValueOn : NSControlStateValueOff;
  }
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
}

- (CGFloat)preferredHeight {
  CGFloat tallest = 0;
  for (NSView *view in _groupViews) tallest = MAX(tallest, NSHeight(view.frame));
  return MIN(tallest + (_tabBar ? ICTabBarHeight : 0), TextStylePanelMostHeight);
}

- (void)reportHeight {
  if (self.onPreferredHeight) self.onPreferredHeight(self.preferredHeight);
}

- (void)setFrame:(NSRect)frame {
  [super setFrame:frame];
  [self layOut];
}

- (void)layOut {
  NSRect bounds = self.bounds;
  CGFloat bar = _tabBar ? ICTabBarHeight : 0;
  _tabBar.frame = NSMakeRect(0, 0, NSWidth(bounds), bar);
  _scroll.frame = NSMakeRect(0, bar, NSWidth(bounds), MAX(0, NSHeight(bounds) - bar));
}

@end
