/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorControls.h"

@import InspectorControls;

#import "TextLookJSON.h"

// Where the controls start: the inspector's label column at the row's width,
// given room for a slider and its readout.
static CGFloat TextCreatorControlX(void) {
  return ICInspectorLabelColumnWidth(TextCreatorRowWidth, 180);
}

static NSTextField *TextCreatorLabel(NSString *text) {
  NSTextField *label = [NSTextField labelWithString:text];
  label.font = ICInspectorTokens.labelFont;
  label.textColor = ICInspectorTokens.labelColor;
  label.frame = NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY, TextCreatorControlX() - ICInspectorLabelInset - 6,
                           ICInspectorTextHeight);
  return label;
}

static NSRect TextCreatorRowFrame(void) {
  return NSMakeRect(0, 0, TextCreatorRowWidth, ICInspectorRowHeight);
}

NSTextField *TextCreatorHeading(NSString *title) {
  NSTextField *heading = [NSTextField labelWithString:title];
  heading.font = [NSFont boldSystemFontOfSize:NSFont.smallSystemFontSize];
  heading.textColor = ICInspectorTokens.labelColor;
  return heading;
}

@implementation TextCreatorSlider {
  ICSliderView *_slider;
  NSTextField *_readout;
  NSString *_format;
}

- (instancetype)initWithLabel:(NSString *)label minimum:(double)minimum maximum:(double)maximum format:(NSString *)format {
  if (!(self = [super initWithFrame:TextCreatorRowFrame()])) return nil;
  _format = [format copy];
  [self addSubview:TextCreatorLabel(label)];
  _slider = [ICSliderView styledSlider];
  _slider.minValue = minimum;
  _slider.maxValue = maximum;
  _slider.continuous = YES;
  _slider.target = self;
  _slider.action = @selector(slid:);
  _slider.frame = NSMakeRect(TextCreatorControlX(), 2, TextCreatorRowWidth - TextCreatorControlX() - 56, 20);
  [self addSubview:_slider];
  _readout = [NSTextField labelWithString:@""];
  _readout.font = ICInspectorTokens.valueFont;
  _readout.textColor = ICInspectorTokens.valueColor;
  _readout.frame = NSMakeRect(TextCreatorRowWidth - 50, ICInspectorLabelY, 50, ICInspectorTextHeight);
  [self addSubview:_readout];
  return self;
}

- (double)value {
  return _slider.doubleValue;
}

- (void)setValue:(double)value {
  _slider.doubleValue = value;
  _readout.stringValue = [NSString stringWithFormat:_format, value];
}

- (void)slid:(id)sender {
  _readout.stringValue = [NSString stringWithFormat:_format, _slider.doubleValue];
  if (self.onChange) self.onChange(_slider.doubleValue);
}

@end

@implementation TextCreatorColour {
  NSView *_swatch;
  NSTextField *_field;
}

- (instancetype)initWithLabel:(NSString *)label {
  if (!(self = [super initWithFrame:TextCreatorRowFrame()])) return nil;
  [self addSubview:TextCreatorLabel(label)];
  _swatch = [[NSView alloc] initWithFrame:NSMakeRect(TextCreatorControlX(), 4, 28, 16)];
  _swatch.wantsLayer = YES;
  _swatch.layer.cornerRadius = 3;
  _swatch.layer.borderWidth = 1;
  _swatch.layer.borderColor = [NSColor colorWithWhite:1 alpha:0.25].CGColor;
  [self addSubview:_swatch];
  _field = [NSTextField textFieldWithString:@""];
  _field.font = ICInspectorTokens.valueFont;
  _field.delegate = self;
  _field.frame = NSMakeRect(TextCreatorControlX() + 36, 2, 100, 20);
  [self addSubview:_field];
  return self;
}

- (void)setColour:(TextColour)colour {
  _colour = colour;
  _field.stringValue = TextHexFromColour(colour);
  CGColorRef swatch = CGColorCreateSRGB(colour.red, colour.green, colour.blue, colour.alpha);
  _swatch.layer.backgroundColor = swatch;
  CGColorRelease(swatch);
}

- (void)controlTextDidEndEditing:(NSNotification *)notification {
  TextColour colour = _colour;
  if (!TextColourFromHex(_field.stringValue, &colour)) {
    self.colour = _colour;
    return;
  }
  self.colour = colour;
  if (self.onChange) self.onChange(colour);
}

@end

@implementation TextCreatorPopUp {
  NSPopUpButton *_button;
  NSArray<NSString *> *_items;
}

- (instancetype)initWithLabel:(NSString *)label items:(NSArray<NSString *> *)items {
  if (!(self = [super initWithFrame:TextCreatorRowFrame()])) return nil;
  _items = [items copy];
  [self addSubview:TextCreatorLabel(label)];
  _button = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(TextCreatorControlX(), 0, 150, 24) pullsDown:NO];
  _button.controlSize = NSControlSizeSmall;
  _button.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
  [_button addItemsWithTitles:items];
  _button.target = self;
  _button.action = @selector(picked:);
  [self addSubview:_button];
  return self;
}

- (NSString *)selection {
  return _button.titleOfSelectedItem ?: @"";
}

- (void)setSelection:(NSString *)selection {
  [_button removeAllItems];
  [_button addItemsWithTitles:_items];
  if (![_items containsObject:selection]) [_button addItemWithTitle:selection];
  [_button selectItemWithTitle:selection];
}

- (void)picked:(id)sender {
  if (self.onChange) self.onChange(self.selection);
}

@end

@implementation TextCreatorLayerHeading

static NSButton *TextCreatorSymbolButton(NSString *symbol, NSString *label, id target, SEL action) {
  NSButton *button = [NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:symbol accessibilityDescription:label]
                                        target:target
                                        action:action];
  button.bordered = NO;
  button.toolTip = label;
  button.frame = NSMakeRect(0, 2, 22, 20);
  return button;
}

- (instancetype)initWithTitle:(NSString *)title canMoveForward:(BOOL)forward canMoveBack:(BOOL)back {
  if (!(self = [super initWithFrame:TextCreatorRowFrame()])) return nil;
  NSTextField *heading = TextCreatorHeading(title);
  heading.frame = NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY, 160, ICInspectorTextHeight);
  [self addSubview:heading];
  NSButton *remove = TextCreatorSymbolButton(@"minus.circle", @"Remove Layer", self, @selector(remove:));
  NSButton *down = TextCreatorSymbolButton(@"chevron.down", @"Move Back", self, @selector(back:));
  NSButton *up = TextCreatorSymbolButton(@"chevron.up", @"Move Forward", self, @selector(forward:));
  up.enabled = forward;
  down.enabled = back;
  CGFloat x = TextCreatorRowWidth - 12;
  for (NSButton *button in @[ remove, down, up ]) {
    x -= NSWidth(button.frame) + 2;
    button.frameOrigin = NSMakePoint(x, 2);
    [self addSubview:button];
  }
  return self;
}

- (void)forward:(id)sender {
  if (self.onMove) self.onMove(YES);
}

- (void)back:(id)sender {
  if (self.onMove) self.onMove(NO);
}

- (void)remove:(id)sender {
  if (self.onRemove) self.onRemove();
}

@end

@implementation TextCreatorSwitch {
  NSButton *_box;
}

- (instancetype)initWithTitle:(NSString *)title {
  if (!(self = [super initWithFrame:TextCreatorRowFrame()])) return nil;
  _box = [NSButton checkboxWithTitle:title target:self action:@selector(toggled:)];
  _box.font = [NSFont boldSystemFontOfSize:NSFont.smallSystemFontSize];
  _box.frame = NSMakeRect(ICInspectorLabelInset - 4, 2, TextCreatorRowWidth - ICInspectorLabelInset, 20);
  [self addSubview:_box];
  return self;
}

- (BOOL)on {
  return _box.state == NSControlStateValueOn;
}

- (void)setOn:(BOOL)on {
  _box.state = on ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)toggled:(id)sender {
  if (self.onChange) self.onChange(self.on);
}

@end
