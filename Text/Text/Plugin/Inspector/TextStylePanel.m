/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStylePanel.h"

@import InspectorControls;

#import "TextExposure.h"

static const CGFloat TextStylePanelMargin = 8, TextStyleHeadingHeight = 24, TextStyleGroupGap = 12;

// The rows draw from the top.
@interface TextStyleRows : NSView
@end

@implementation TextStyleRows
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
  TextStyleRows *_content;
  NSMutableArray<NSView *> *_rows;
  NSMutableArray<TextStyleBinding *> *_bindings;
  // The controls shown, to rebuild only when they change.
  NSString *_shown;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  self.drawsBackground = NO;
  self.hasVerticalScroller = YES;
  self.autohidesScrollers = YES;
  _content = [[TextStyleRows alloc] initWithFrame:NSMakeRect(0, 0, NSWidth(frame), 0)];
  self.documentView = _content;
  _rows = [NSMutableArray array];
  _bindings = [NSMutableArray array];
  return self;
}

- (NSArray<NSView *> *)rows {
  return [_rows copy];
}

// Each layer's offered controls by name, with the layer's title, so a
// change of template or of what it offers rebuilds the rows.
static NSString *TextStyleShape(NSArray<TextExposedGroup *> *groups) {
  NSMutableString *shape = [NSMutableString string];
  for (TextExposedGroup *group in groups) {
    [shape appendFormat:@"%lu:%@", (unsigned long)group.layerIndex, group.title];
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
  for (NSView *row in _rows) [row removeFromSuperview];
  [_rows removeAllObjects];
  [_bindings removeAllObjects];
  CGFloat width = NSWidth(self.frame);
  if (!groups.count) {
    ICEmptyState *empty = [[ICEmptyState alloc] initWithSymbolName:@"paintpalette"];
    empty.message = @"This style has nothing to adjust.";
    empty.frame = NSMakeRect(0, 0, width, 120);
    [self add:empty];
  }
  for (TextExposedGroup *group in groups) {
    NSTextField *heading = ICHeadingLabel(group.title);
    heading.frame = NSMakeRect(ICInspectorLabelInset, 0, width - ICInspectorLabelInset, TextStyleHeadingHeight);
    [self add:heading];
    for (SSParameter *parameter in group.parameters) [self addRowsFor:parameter layer:group.layerIndex];
  }
  [self layOut];
}

- (void)add:(NSView *)row {
  [_rows addObject:row];
  [_content addSubview:row];
}

- (void)bind:(NSView *)row parameter:(SSParameter *)parameter layer:(NSUInteger)layerIndex axis:(NSInteger)axis {
  TextStyleBinding *binding = [[TextStyleBinding alloc] init];
  binding.layerIndex = layerIndex;
  binding.parameter = parameter;
  binding.axis = axis;
  binding.row = row;
  [_bindings addObject:binding];
  row.frame = NSMakeRect(0, 0, NSWidth(self.frame), ICInspectorRowHeight);
  [self add:row];
}

- (void)edit:(NSUInteger)layerIndex parameter:(SSParameter *)parameter value:(simd_float4)value {
  if (self.onEdit) self.onEdit(layerIndex, parameter, value);
}

- (void)addRowsFor:(SSParameter *)parameter layer:(NSUInteger)layerIndex {
  __weak TextStylePanel *weakSelf = self;
  switch (parameter.kind) {
  case SSParameterColor: {
    ICColorRow *row = [[ICColorRow alloc] initWithLabel:parameter.label];
    row.onChange = ^(NSColor *color) {
      [weakSelf edit:layerIndex parameter:parameter value:TextStyleValueOfColour(color)];
    };
    [self bind:row parameter:parameter layer:layerIndex axis:0];
    break;
  }
  case SSParameterBool: {
    ICSwitchRow *row = [[ICSwitchRow alloc] initWithTitle:parameter.label];
    row.onChange = ^(BOOL on) {
      [weakSelf edit:layerIndex parameter:parameter value:(simd_float4){on ? 1 : 0, 0, 0, 0}];
    };
    [self bind:row parameter:parameter layer:layerIndex axis:0];
    break;
  }
  case SSParameterFloat:
  case SSParameterInt:
    [self addSlider:parameter.label parameter:parameter layer:layerIndex axis:0 minimum:parameter.minimum maximum:parameter.maximum];
    break;
  case SSParameterPoint: {
    // A point is in ems from the text box's centre, as in the Creator.
    simd_float4 value = [_look.layers[layerIndex] valueForParameter:parameter];
    float reach = MAX(fabsf(value.x), fabsf(value.y)) > 4 ? 12 : 4;
    [self addSlider:[parameter.label stringByAppendingString:@" X"] parameter:parameter layer:layerIndex axis:0 minimum:-reach maximum:reach];
    [self addSlider:[parameter.label stringByAppendingString:@" Y"] parameter:parameter layer:layerIndex axis:1 minimum:-reach maximum:reach];
    break;
  }
  }
}

- (void)addSlider:(NSString *)label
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
}

- (void)layOut {
  CGFloat width = NSWidth(self.frame), y = TextStylePanelMargin;
  for (NSView *row in _rows) {
    BOOL heading = [row isKindOfClass:NSTextField.class];
    if (heading && row != _rows.firstObject) y += TextStyleGroupGap;
    CGFloat x = heading ? ICInspectorLabelInset : 0;
    row.frame = NSMakeRect(x, y, width - x, NSHeight(row.frame));
    y += NSHeight(row.frame);
  }
  _content.frame = NSMakeRect(0, 0, width, MAX(y + TextStylePanelMargin, NSHeight(self.frame)));
}

@end
