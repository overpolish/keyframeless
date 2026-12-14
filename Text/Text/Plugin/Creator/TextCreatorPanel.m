/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorPanel_Private.h"

@import InspectorControls;

#import "TextCreatorMotion.h"

static const CGFloat TextPanelSectionGap = 10;

@interface TextCreatorPanel () <NSTextFieldDelegate>
@end

@implementation TextCreatorPanel {
  NSMutableArray<NSView *> *_rows;
  NSTextField *_name;
}

- (BOOL)isFlipped {
  return YES;
}

- (instancetype)initWithModel:(TextCreatorModel *)model {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, TextCreatorPanelWidth, 100)])) return nil;
  _model = model;
  _rows = [NSMutableArray array];
  [self build];
  return self;
}

- (void)reload {
  [self build];
}

- (void)build {
  for (NSView *row in _rows) [row removeFromSuperview];
  [_rows removeAllObjects];
  [self addNameRow];
  [self addTypeRows];
  [self addAccentRows];
  [self addWordRows];
  [self addLayerRows];
  [self addMotionRows];
  [self layOut];
}

- (void)changed {
  if (self.onChange) self.onChange();
}

- (void)add:(NSView *)row {
  [_rows addObject:row];
  [self addSubview:row];
}

- (void)addGap {
  [_rows addObject:[[NSView alloc] initWithFrame:NSMakeRect(0, 0, TextCreatorPanelWidth, TextPanelSectionGap)]];
}

- (void)layOut {
  CGFloat y = 8;
  for (NSView *row in _rows) {
    row.frame = NSMakeRect(0, y, TextCreatorPanelWidth, NSHeight(row.frame));
    y += NSHeight(row.frame);
  }
  self.frame = NSMakeRect(0, 0, TextCreatorPanelWidth, y + 8);
}

- (void)slider:(NSString *)label
       minimum:(double)minimum
       maximum:(double)maximum
        suffix:(NSString *)suffix
        digits:(NSUInteger)digits
         value:(double)value
        change:(void (^)(TextCreatorModel *model, double value))change {
  ICSliderRow *slider = [[ICSliderRow alloc] initWithLabel:label identifier:0 suffix:suffix fractionDigits:digits];
  slider.sliderView.minValue = minimum;
  slider.sliderView.maxValue = maximum;
  slider.sliderView.doubleValue = value;
  slider.fields.firstObject.doubleValue = value;
  // Value fields start disabled until a host refresh shows a value; the
  // Creator edits its own model, so they are live from the start.
  slider.enabled = YES;
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  slider.onValueCommit = ^(ICValueTextField *field) {
    change(model, field.doubleValue);
    [weakSelf changed];
  };
  [self add:slider];
}

static NSColor *TextNSColor(TextColour colour) {
  return [NSColor colorWithSRGBRed:colour.red green:colour.green blue:colour.blue alpha:colour.alpha];
}

static TextColour TextColourOf(NSColor *color) {
  NSColor *sRGB = [color colorUsingColorSpace:NSColorSpace.sRGBColorSpace] ?: NSColor.whiteColor;
  return (TextColour){sRGB.redComponent, sRGB.greenComponent, sRGB.blueComponent, sRGB.alphaComponent};
}

- (void)colour:(NSString *)label value:(TextColour)value change:(void (^)(TextCreatorModel *model, TextColour colour))change {
  ICColorRow *row = [[ICColorRow alloc] initWithLabel:label];
  row.color = TextNSColor(value);
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  row.onChange = ^(NSColor *color) {
    change(model, TextColourOf(color));
    [weakSelf changed];
  };
  [self add:row];
}

- (void)switchNamed:(NSString *)title value:(BOOL)value change:(void (^)(TextCreatorModel *model, BOOL on))change {
  ICSwitchRow *row = [[ICSwitchRow alloc] initWithTitle:title];
  row.on = value;
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  row.onChange = ^(BOOL on) {
    change(model, on);
    [weakSelf changed];
  };
  [self add:row];
}

- (void)addNameRow {
  ICFormRow *row = [[ICFormRow alloc] initWithLabel:@"Name"];
  row.frameSize = NSMakeSize(TextCreatorPanelWidth, ICInspectorRowHeight);
  _name = [NSTextField textFieldWithString:_model.name];
  _name.delegate = self;
  _name.frame = NSMakeRect(row.controlX, 2, row.controlWidth, 20);
  [row addSubview:_name];
  [self add:row];
  [self addGap];
}

- (void)controlTextDidChange:(NSNotification *)notification {
  _model.name = _name.stringValue;
}

- (void)addTypeRows {
  NSTextField *heading = ICHeadingLabel(@"Type");
  heading.frame = NSMakeRect(ICInspectorLabelInset, 0, TextCreatorPanelWidth - ICInspectorLabelInset, 20);
  [self add:heading];
  ICFontRow *font = [[ICFontRow alloc] initWithLabel:@"Font" catalog:ICFontCatalog.installed];
  font.frame = NSMakeRect(0, 0, TextCreatorPanelWidth, NSHeight(font.frame));
  font.fontName = _model.fontName;
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  font.onFontChange = ^(NSString *postScriptName) {
    model.fontName = postScriptName;
    [weakSelf changed];
  };
  [self add:font];
  [self colour:@"Color" value:_model.textColour change:^(TextCreatorModel *m, TextColour c) { m.textColour = c; }];
  [self addAlignmentRow];
  [self slider:@"Line Spacing" minimum:-0.5 maximum:2 suffix:@"" digits:2 value:_model.lineSpacing
        change:^(TextCreatorModel *m, double v) { m.lineSpacing = v; }];
  [self slider:@"Tracking" minimum:-20 maximum:100 suffix:@"%" digits:0 value:_model.tracking
        change:^(TextCreatorModel *m, double v) { m.tracking = v; }];
  [self switchNamed:@"All Capitals" value:_model.allCaps change:^(TextCreatorModel *m, BOOL on) { m.allCaps = on; }];
  [self addArrangementRows];
  [self addGap];
}

- (void)addAlignmentRow {
  NSArray *alignments = @[
    [[ICChoice alloc] initWithSymbolName:@"text.alignleft" label:@"Align Left"],
    [[ICChoice alloc] initWithSymbolName:@"text.aligncenter" label:@"Align Center"],
    [[ICChoice alloc] initWithSymbolName:@"text.alignright" label:@"Align Right"]
  ];
  NSArray *anchors = @[
    [[ICChoice alloc] initWithSymbolName:@"align.vertical.top" label:@"Anchor Top"],
    [[ICChoice alloc] initWithSymbolName:@"align.vertical.center" label:@"Anchor Middle"],
    [[ICChoice alloc] initWithSymbolName:@"align.vertical.bottom" label:@"Anchor Bottom"]
  ];
  ICChoiceRow *row = [[ICChoiceRow alloc] initWithLabel:@"Alignment" groups:@[ alignments, anchors ]];
  row.frame = NSMakeRect(0, 0, TextCreatorPanelWidth, NSHeight(row.frame));
  [row selectIndex:_model.alignment inGroup:0];
  [row selectIndex:_model.anchor inGroup:1];
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  row.onChoice = ^(NSUInteger group, NSInteger index) {
    if (group == 0)
      model.alignment = (TextAlignment)index;
    else
      model.anchor = (TextAnchor)index;
    [weakSelf changed];
  };
  [self add:row];
}

- (void)addMotionRows {
  NSTextField *heading = ICHeadingLabel(@"Motion");
  heading.frame = NSMakeRect(ICInspectorLabelInset, 0, TextCreatorPanelWidth - ICInspectorLabelInset, 20);
  [self add:heading];
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  // Word by Word is how each word comes on as it is said, so it sits by In.
  NSArray<NSNumber *> *kinds = @[ @(TextMotionPhaseIn), @(TextMotionPhaseWords), @(TextMotionPhaseHold), @(TextMotionPhaseOut) ];
  NSArray<NSString *> *labels = @[ @"In", @"Word by Word", @"Hold", @"Out" ];
  for (NSUInteger i = 0; i < kinds.count; ++i) {
    TextMotionPhaseKind kind = kinds[i].integerValue;
    ICPopUpRow *row = [[ICPopUpRow alloc] initWithLabel:labels[i] items:TextMotionPresetNames(kind)];
    row.selection = TextMotionPresetName(TextCreatorPhase(_model, kind), kind) ?: @"Custom";
    row.onChange = ^(NSString *selection) {
      if ([selection isEqualToString:@"Custom"]) return;
      TextMotionPhase *picked = TextMotionPreset(selection, kind);
      if (kind == TextMotionPhaseIn) model.inPhase = picked;
      else if (kind == TextMotionPhaseWords) model.wordsPhase = picked;
      else if (kind == TextMotionPhaseHold) model.holdPhase = picked;
      else model.outPhase = picked;
      [weakSelf changed];
    };
    [self add:row];
  }
  // Indexed by TextMotionBlur.
  NSArray<NSString *> *blurs = @[ @"Blend", @"Smear", @"Off" ];
  ICPopUpRow *blur = [[ICPopUpRow alloc] initWithLabel:@"Motion Blur" items:blurs];
  blur.selection = blurs[_model.motionBlur];
  blur.onChange = ^(NSString *selection) {
    NSUInteger index = [blurs indexOfObject:selection];
    if (index == NSNotFound) return;
    model.motionBlur = (TextMotionBlur)index;
    [weakSelf changed];
  };
  [self add:blur];
}

@end
