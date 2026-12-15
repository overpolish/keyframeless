/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICColorRow.h"

#import "ICValueTextField.h"
#import "InspectorTokens.h"

NSColor *ICColorFromHex(NSString *hex) {
  NSString *digits = [hex hasPrefix:@"#"] ? [hex substringFromIndex:1] : hex;
  if (digits.length != 6 && digits.length != 8) return nil;
  unsigned long long value = 0;
  NSScanner *scanner = [NSScanner scannerWithString:digits];
  if (![scanner scanHexLongLong:&value] || !scanner.isAtEnd) return nil;
  if (digits.length == 6) value = value << 8 | 0xff;
  return [NSColor colorWithSRGBRed:(value >> 24 & 0xff) / 255.0
                             green:(value >> 16 & 0xff) / 255.0
                              blue:(value >> 8 & 0xff) / 255.0
                             alpha:(value & 0xff) / 255.0];
}

static unsigned ICByte(CGFloat component) {
  return (unsigned)lround(MIN(MAX(component, 0), 1) * 255);
}

NSString *ICHexFromColor(NSColor *color) {
  NSColor *sRGB = [color colorUsingColorSpace:NSColorSpace.sRGBColorSpace] ?: NSColor.blackColor;
  return [NSString stringWithFormat:@"#%02x%02x%02x%02x", ICByte(sRGB.redComponent), ICByte(sRGB.greenComponent),
                                    ICByte(sRGB.blueComponent), ICByte(sRGB.alphaComponent)];
}

@implementation ICColorRow {
  ICColorWell *_swatch;
}

- (instancetype)initWithLabel:(NSString *)label {
  if (!(self = [super initWithLabel:label])) return nil;
  _swatch = [[ICColorWell alloc] initWithFrame:NSZeroRect];
  __weak ICColorRow *weakSelf = self;
  _swatch.onChange = ^(NSColor *color) {
    ICColorRow *row = weakSelf;
    if (!row) return;
    row->_color = [color copy];
    row->_hexField.stringValue = ICHexFromColor(color);
    [row layOutControls];
    if (row.onChange) row.onChange(color);
  };
  [self addSubview:_swatch];
  // A value field: no focus ring, the host's accent for caret and selection,
  // and a click outside it or Escape ends the edit, as the sliders' fields do.
  _hexField = [ICValueTextField valueField];
  _hexField.scrubDisabled = YES;
  _hexField.delegate = self;
  [self addSubview:_hexField];
  self.color = NSColor.whiteColor;
  [self layOutControls];
  return self;
}

// The hex ends where the inspector's values do, on the line its sliders'
// values sit on, and the swatch sits just before its text, however wide.
- (void)layOutControls {
  CGFloat end = ICInspectorValueEdge(NSWidth(self.bounds)) + ICInspectorFieldTextInset;
  CGFloat text = ceil([_hexField.stringValue sizeWithAttributes:@{NSFontAttributeName : _hexField.font}].width) + 2 * ICInspectorFieldTextInset;
  CGFloat start = MAX(self.controlX + 34, end - text);
  _hexField.frame = NSMakeRect(start, ICInspectorLabelY - ICInspectorValueDrop, MAX(0, end - start), ICInspectorTextHeight);
  _swatch.frame = NSMakeRect(start - 34, 4, 28, 16);
}

- (void)setColor:(NSColor *)color {
  _color = [color copy];
  _hexField.stringValue = ICHexFromColor(color);
  _swatch.color = color;
  [self layOutControls];
}

- (BOOL)opensColorPanel {
  return _swatch.opensColorPanel;
}

- (void)setOpensColorPanel:(BOOL)opensColorPanel {
  _swatch.opensColorPanel = opensColorPanel;
}

- (ICColorWell *)well {
  return _swatch;
}

- (void)controlTextDidEndEditing:(NSNotification *)notification {
  NSColor *color = ICColorFromHex(_hexField.stringValue);
  if (!color) {
    self.color = _color;
    return;
  }
  self.color = color;
  if (self.onChange) self.onChange(color);
}

@end
