/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorPanel.h"

@import InspectorControls;

#import "TextMotionPresets.h"

static const CGFloat TextPanelSectionGap = 10;

@interface TextCreatorPanel () <NSTextFieldDelegate>
@end

@implementation TextCreatorPanel {
  TextCreatorModel *_model;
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

- (void)build {
  for (NSView *row in _rows) [row removeFromSuperview];
  [_rows removeAllObjects];
  [self addNameRow];
  [self addTypeRows];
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

// The stack front first, as layers read in an editor, each under a heading
// that moves or removes it, then a pop-up that adds one. A change to the
// stack itself rebuilds the panel.
- (void)addLayerRows {
  NSTextField *heading = ICHeadingLabel(@"Layers");
  heading.frame = NSMakeRect(ICInspectorLabelInset, 0, TextCreatorPanelWidth - ICInspectorLabelInset, 20);
  [self add:heading];
  NSMutableArray<TextLayer *> *layers = _model.layers;
  __weak TextCreatorPanel *weakSelf = self;
  for (NSUInteger index = layers.count; index-- > 0;) {
    TextLayer *layer = layers[index];
    ICListItemHeading *title =
        [[ICListItemHeading alloc] initWithTitle:TextLayerKindNames()[layer.kind].capitalizedString
                                        canMoveForward:index + 1 < layers.count
                                           canMoveBack:index > 0];
    TextCreatorModel *model = _model;
    title.onMove = ^(BOOL forward) {
      [model moveLayerAtIndex:index forward:forward];
      [weakSelf structureChanged];
    };
    title.onRemove = ^{
      [model.layers removeObjectAtIndex:index];
      [weakSelf structureChanged];
    };
    [self add:title];
    [self addRowsForLayer:layer];
  }
  ICPopUpRow *add = [[ICPopUpRow alloc] initWithLabel:@"Add Layer"
                                                            items:@[ @"Outline", @"Shadow", @"Glow", @"Background", @"Face" ]];
  add.selection = @"Choose…";
  TextCreatorModel *model = _model;
  add.onChange = ^(NSString *selection) {
    NSUInteger kind = [TextLayerKindNames() indexOfObject:selection.lowercaseString];
    if (kind == NSNotFound) return;
    [model addLayerOfKind:(TextLayerKind)kind];
    [weakSelf structureChanged];
  };
  [self add:add];
  [self addGap];
}

- (void)addRowsForLayer:(TextLayer *)layer {
  if (layer.kind == TextLayerFace) return;
  if (layer.kind == TextLayerBackground) {
    ICPopUpRow *shape = [[ICPopUpRow alloc] initWithLabel:@"Shape" items:@[ @"Block", @"Lines" ]];
    shape.selection = layer.shape == TextBackgroundLines ? @"Lines" : @"Block";
    __weak TextCreatorPanel *weakSelf = self;
    shape.onChange = ^(NSString *selection) {
      layer.shape = [selection isEqualToString:@"Lines"] ? TextBackgroundLines : TextBackgroundBlock;
      [weakSelf changed];
    };
    [self add:shape];
  }
  [self colour:@"Color" value:layer.colour change:^(TextCreatorModel *m, TextColour c) { layer.colour = c; }];
  switch (layer.kind) {
  case TextLayerOutline: {
    [self slider:@"Width" minimum:0 maximum:0.3 suffix:@"" digits:2 value:layer.width
          change:^(TextCreatorModel *m, double v) { layer.width = v; }];
    break;
  }
  case TextLayerShadow: {
    [self slider:@"Distance" minimum:0 maximum:0.5 suffix:@"" digits:2 value:layer.distance
          change:^(TextCreatorModel *m, double v) { layer.distance = v; }];
    [self slider:@"Softness" minimum:0 maximum:0.6 suffix:@"" digits:2 value:layer.softness
          change:^(TextCreatorModel *m, double v) { layer.softness = v; }];
    [self slider:@"Angle" minimum:0 maximum:360 suffix:@"°" digits:0 value:layer.angle
          change:^(TextCreatorModel *m, double v) { layer.angle = v; }];
    break;
  }
  case TextLayerGlow: {
    [self slider:@"Radius" minimum:0 maximum:1 suffix:@"" digits:2 value:layer.radius
          change:^(TextCreatorModel *m, double v) { layer.radius = v; }];
    break;
  }
  case TextLayerBackground: {
    [self slider:@"Padding" minimum:0 maximum:1 suffix:@"" digits:2 value:layer.padding
          change:^(TextCreatorModel *m, double v) { layer.padding = v; }];
    [self slider:@"Corners" minimum:0 maximum:1 suffix:@"" digits:2 value:layer.radius
          change:^(TextCreatorModel *m, double v) { layer.radius = v; }];
    break;
  }
  case TextLayerFace:
    break;
  }
}

// Rebuilt on the next turn of the run loop, since the control that asked is
// one of the rows being replaced.
- (void)structureChanged {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self build];
    [self changed];
  });
}

- (void)addMotionRows {
  NSTextField *heading = ICHeadingLabel(@"Motion");
  heading.frame = NSMakeRect(ICInspectorLabelInset, 0, TextCreatorPanelWidth - ICInspectorLabelInset, 20);
  [self add:heading];
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  for (int out = 0; out < 2; ++out) {
    ICPopUpRow *row = [[ICPopUpRow alloc] initWithLabel:out ? @"Out" : @"In"
                                                              items:TextMotionPresetNames(out)];
    row.selection = TextMotionPresetName(out ? _model.outPhase : _model.inPhase, out) ?: @"Custom";
    row.onChange = ^(NSString *selection) {
      if ([selection isEqualToString:@"Custom"]) return;
      if (out)
        model.outPhase = TextMotionPreset(selection, YES);
      else
        model.inPhase = TextMotionPreset(selection, NO);
      [weakSelf changed];
    };
    [self add:row];
  }
}

@end
