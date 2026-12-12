/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICColorRow.h"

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
  NSView *_swatch;
}

- (instancetype)initWithLabel:(NSString *)label {
  if (!(self = [super initWithLabel:label])) return nil;
  _swatch = [[NSView alloc] initWithFrame:NSZeroRect];
  _swatch.wantsLayer = YES;
  _swatch.layer.cornerRadius = 3;
  _swatch.layer.borderWidth = 1;
  _swatch.layer.borderColor = [NSColor colorWithWhite:1 alpha:0.25].CGColor;
  [self addSubview:_swatch];
  _hexField = [NSTextField textFieldWithString:@""];
  _hexField.font = ICInspectorTokens.valueFont;
  _hexField.delegate = self;
  [self addSubview:_hexField];
  self.color = NSColor.whiteColor;
  [self layOutControls];
  return self;
}

- (void)layOutControls {
  _swatch.frame = NSMakeRect(self.controlX, 4, 28, 16);
  _hexField.frame = NSMakeRect(self.controlX + 36, 2, MIN(100, MAX(0, self.controlWidth - 36)), 20);
}

- (void)setColor:(NSColor *)color {
  _color = [color copy];
  _hexField.stringValue = ICHexFromColor(color);
  _swatch.layer.backgroundColor = color.CGColor;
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
