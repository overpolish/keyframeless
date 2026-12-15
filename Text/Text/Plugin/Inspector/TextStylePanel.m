/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStylePanel.h"

#import "TextExposure.h"

static const CGFloat TextStylePanelMargin = 8, TextStyleHeadingHeight = 24, TextStyleEmptyHeight = 120;
// The panel's side margin, where its header's title starts.
static const CGFloat TextStylePanelInset = 14;

// An inspector row leaves room on the left for the host's link badges and on
// the right for its keyframe controls, neither of which the panel has, so each
// row is widened past both: its label starts at the panel's margin and its
// values end at the same margin from the right.
static NSRect TextStyleRowFrame(CGFloat width, CGFloat y) {
  CGFloat x = TextStylePanelInset - ICInspectorLabelInset;
  return NSMakeRect(x, y, width - TextStylePanelInset - x - ICInspectorValueEdge(0), ICInspectorRowHeight);
}

// One layer's rows, drawn from the top.
@interface TextStyleGroupView : NSView
@end

@implementation TextStyleGroupView
- (BOOL)isFlipped {
  return YES;
}
@end

// One row and what it edits: a control, or one axis of a point's.
@interface TextStyleBinding : NSObject
@property(nonatomic) NSUInteger layerIndex;
@property(nonatomic) SSParameter *parameter;
@property(nonatomic) NSInteger axis;
@property(nonatomic) NSView *row;
@end

@implementation TextStyleBinding
@end

static NSColor *TextStyleColour(simd_float4 value) {
  return [NSColor colorWithSRGBRed:value.x green:value.y blue:value.z alpha:value.w];
}

static simd_float4 TextStyleValueOfColour(NSColor *color) {
  NSColor *sRGB = [color colorUsingColorSpace:NSColorSpace.sRGBColorSpace] ?: NSColor.whiteColor;
  return (simd_float4){(float)sRGB.redComponent, (float)sRGB.greenComponent, (float)sRGB.blueComponent, (float)sRGB.alphaComponent};
}

@implementation TextStylePanel {
  NSScrollView *_scroll;
  NSMutableArray<TextStyleGroupView *> *_groupViews;
  NSMutableArray<NSString *> *_titles;
  NSMutableArray<NSView *> *_rows;
  NSMutableArray<TextStyleBinding *> *_bindings;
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
  _rows = [NSMutableArray array];
  _bindings = [NSMutableArray array];
  return self;
}

- (NSArray<NSView *> *)rows {
  return [_rows copy];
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

- (void)showValueOf:(TextStyleBinding *)binding {
  if (binding.layerIndex >= _look.layers.count) return;
  simd_float4 value = [_look.layers[binding.layerIndex] valueForParameter:binding.parameter];
  if ([binding.row isKindOfClass:ICColorRow.class]) {
    ICColorRow *row = (ICColorRow *)binding.row;
    if (!simd_equal(TextStyleValueOfColour(row.color), value)) row.color = TextStyleColour(value);
  } else if ([binding.row isKindOfClass:ICSwitchRow.class]) {
    ((ICSwitchRow *)binding.row).on = value.x > 0.5f;
  } else if ([binding.row isKindOfClass:ICSliderRow.class]) {
    ICSliderRow *row = (ICSliderRow *)binding.row;
    if (row.interacting) return;
    double shown = binding.axis == 1 ? value.y : value.x;
    row.sliderView.doubleValue = shown;
    row.fields.firstObject.doubleValue = shown;
  }
}

- (void)buildGroups:(NSArray<TextExposedGroup *> *)groups {
  for (NSView *view in _groupViews) [view removeFromSuperview];
  [_groupViews removeAllObjects];
  [_titles removeAllObjects];
  [_rows removeAllObjects];
  [_bindings removeAllObjects];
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
    for (SSParameter *parameter in group.parameters)
      for (NSView *row in [self rowsFor:parameter layer:group.layerIndex]) {
        row.frame = TextStyleRowFrame(width, y);
        [view addSubview:row];
        y += ICInspectorRowHeight;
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
  [self showSelectedGroup];
  [self reportHeight];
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

- (void)edit:(NSUInteger)layerIndex parameter:(SSParameter *)parameter value:(simd_float4)value {
  if (self.onEdit) self.onEdit(layerIndex, parameter, value);
}

- (TextStyleBinding *)bind:(NSView *)row parameter:(SSParameter *)parameter layer:(NSUInteger)layerIndex axis:(NSInteger)axis {
  TextStyleBinding *binding = [[TextStyleBinding alloc] init];
  binding.layerIndex = layerIndex;
  binding.parameter = parameter;
  binding.axis = axis;
  binding.row = row;
  [_bindings addObject:binding];
  [_rows addObject:row];
  return binding;
}

- (NSArray<NSView *> *)rowsFor:(SSParameter *)parameter layer:(NSUInteger)layerIndex {
  __weak TextStylePanel *weakSelf = self;
  switch (parameter.kind) {
  case SSParameterColor: {
    ICColorRow *row = [[ICColorRow alloc] initWithLabel:parameter.label];
    row.opensColorPanel = YES;
    row.onChange = ^(NSColor *color) {
      [weakSelf edit:layerIndex parameter:parameter value:TextStyleValueOfColour(color)];
    };
    [self bind:row parameter:parameter layer:layerIndex axis:0];
    return @[ row ];
  }
  case SSParameterBool: {
    ICSwitchRow *row = [[ICSwitchRow alloc] initWithTitle:parameter.label];
    row.onChange = ^(BOOL on) {
      [weakSelf edit:layerIndex parameter:parameter value:(simd_float4){on ? 1 : 0, 0, 0, 0}];
    };
    [self bind:row parameter:parameter layer:layerIndex axis:0];
    return @[ row ];
  }
  case SSParameterFloat:
  case SSParameterInt:
    return @[ [self slider:parameter.label parameter:parameter layer:layerIndex axis:0 minimum:parameter.minimum maximum:parameter.maximum] ];
  case SSParameterPoint: {
    // A point is in ems from the text box's centre, as in the Creator.
    simd_float4 value = [_look.layers[layerIndex] valueForParameter:parameter];
    float reach = MAX(fabsf(value.x), fabsf(value.y)) > 4 ? 12 : 4;
    return @[
      [self slider:[parameter.label stringByAppendingString:@" X"] parameter:parameter layer:layerIndex axis:0 minimum:-reach maximum:reach],
      [self slider:[parameter.label stringByAppendingString:@" Y"] parameter:parameter layer:layerIndex axis:1 minimum:-reach maximum:reach]
    ];
  }
  }
  return @[];
}

- (ICSliderRow *)slider:(NSString *)label
              parameter:(SSParameter *)parameter
                  layer:(NSUInteger)layerIndex
                   axis:(NSInteger)axis
                minimum:(double)minimum
                maximum:(double)maximum {
  NSUInteger digits = parameter.kind == SSParameterInt ? 0 : 2;
  ICSliderRow *row = [[ICSliderRow alloc] initWithLabel:label identifier:0 suffix:@"" fractionDigits:digits];
  row.sliderView.minValue = minimum;
  row.sliderView.maxValue = maximum;
  // Value fields start disabled until a host refresh shows a value; the
  // panel shows one as it builds.
  row.enabled = YES;
  __weak TextStylePanel *weakSelf = self;
  row.onValueCommit = ^(ICValueTextField *field) {
    TextStylePanel *panel = weakSelf;
    if (!panel || layerIndex >= panel->_look.layers.count) return;
    simd_float4 value = [panel->_look.layers[layerIndex] valueForParameter:parameter];
    if (axis == 1) value.y = (float)field.doubleValue;
    else value.x = (float)field.doubleValue;
    [panel edit:layerIndex parameter:parameter value:value];
  };
  [self bind:row parameter:parameter layer:layerIndex axis:axis];
  return row;
}

@end
