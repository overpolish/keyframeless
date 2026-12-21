/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStylePanel_Private.h"

@implementation TextStyleBinding
@end

static NSColor *TextStyleColour(simd_float4 value) {
  return [NSColor colorWithSRGBRed:value.x green:value.y blue:value.z alpha:value.w];
}

static simd_float4 TextStyleValueOfColour(NSColor *color) {
  NSColor *sRGB = [color colorUsingColorSpace:NSColorSpace.sRGBColorSpace] ?: NSColor.whiteColor;
  return (simd_float4){(float)sRGB.redComponent, (float)sRGB.greenComponent, (float)sRGB.blueComponent, (float)sRGB.alphaComponent};
}

@implementation TextStylePanel (Rows)

- (BOOL)showsLayer:(NSUInteger)layerIndex {
  return layerIndex == TextStyleTextGroup || layerIndex < self.look.layers.count;
}

- (void)showValueOf:(TextStyleBinding *)binding {
  if (![self showsLayer:binding.layerIndex]) return;
  simd_float4 value = [self valueOfParameter:binding.parameter layer:binding.layerIndex];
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

- (void)edit:(NSUInteger)layerIndex parameter:(SSParameter *)parameter value:(simd_float4)value {
  if (self.onEdit) self.onEdit(layerIndex, parameter, value);
}

- (TextStyleBinding *)bind:(NSView *)row parameter:(SSParameter *)parameter layer:(NSUInteger)layerIndex axis:(NSInteger)axis {
  TextStyleBinding *binding = [[TextStyleBinding alloc] init];
  binding.layerIndex = layerIndex;
  binding.parameter = parameter;
  binding.axis = axis;
  binding.row = row;
  [self.bindings addObject:binding];
  [self.rowViews addObject:row];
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
    simd_float4 value = [self valueOfParameter:parameter layer:layerIndex];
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
  NSUInteger digits = parameter.kind == SSParameterInt || layerIndex == TextStyleTextGroup ? 0 : 2;
  ICSliderRow *row = [[ICSliderRow alloc] initWithLabel:label identifier:0 suffix:@"" fractionDigits:digits];
  row.sliderView.minValue = minimum;
  row.sliderView.maxValue = maximum;
  // Value fields start disabled until a host refresh shows a value; the
  // panel shows one as it builds.
  row.enabled = YES;
  __weak TextStylePanel *weakSelf = self;
  row.onValueCommit = ^(ICValueTextField *field) {
    TextStylePanel *panel = weakSelf;
    if (![panel showsLayer:layerIndex]) return;
    simd_float4 value = [panel valueOfParameter:parameter layer:layerIndex];
    if (axis == 1) value.y = (float)field.doubleValue;
    else value.x = (float)field.doubleValue;
    [panel edit:layerIndex parameter:parameter value:value];
  };
  [self bind:row parameter:parameter layer:layerIndex axis:axis];
  return row;
}

@end
