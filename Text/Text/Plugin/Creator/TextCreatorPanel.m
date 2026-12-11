/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorPanel.h"

@import InspectorControls;

#import "TextCreatorControls.h"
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
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, TextCreatorRowWidth, 100)])) return nil;
  _model = model;
  _rows = [NSMutableArray array];
  [self addNameRow];
  [self addTypeRows];
  [self addEffectRows];
  [self addMotionRows];
  [self layOut];
  return self;
}

- (void)changed {
  if (self.onChange) self.onChange();
}

- (void)add:(NSView *)row {
  [_rows addObject:row];
  [self addSubview:row];
}

- (void)addGap {
  [_rows addObject:[[NSView alloc] initWithFrame:NSMakeRect(0, 0, TextCreatorRowWidth, TextPanelSectionGap)]];
}

- (void)layOut {
  CGFloat y = 8;
  for (NSView *row in _rows) {
    row.frame = NSMakeRect(0, y, TextCreatorRowWidth, NSHeight(row.frame));
    y += NSHeight(row.frame);
  }
  self.frame = NSMakeRect(0, 0, TextCreatorRowWidth, y + 8);
}

- (TextCreatorSlider *)slider:(NSString *)label
                      minimum:(double)minimum
                      maximum:(double)maximum
                       format:(NSString *)format
                        value:(double)value
                       change:(void (^)(TextCreatorModel *model, double value))change {
  TextCreatorSlider *slider = [[TextCreatorSlider alloc] initWithLabel:label minimum:minimum maximum:maximum format:format];
  slider.value = value;
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  slider.onChange = ^(double newValue) {
    change(model, newValue);
    [weakSelf changed];
  };
  [self add:slider];
  return slider;
}

- (void)colour:(NSString *)label value:(TextColour)value change:(void (^)(TextCreatorModel *model, TextColour colour))change {
  TextCreatorColour *row = [[TextCreatorColour alloc] initWithLabel:label];
  row.colour = value;
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  row.onChange = ^(TextColour colour) {
    change(model, colour);
    [weakSelf changed];
  };
  [self add:row];
}

- (void)switchNamed:(NSString *)title value:(BOOL)value change:(void (^)(TextCreatorModel *model, BOOL on))change {
  TextCreatorSwitch *row = [[TextCreatorSwitch alloc] initWithTitle:title];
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
  NSView *row = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, TextCreatorRowWidth, 28)];
  NSTextField *label = [NSTextField labelWithString:@"Name"];
  label.font = ICInspectorTokens.labelFont;
  label.textColor = ICInspectorTokens.labelColor;
  CGFloat column = ICInspectorLabelColumnWidth(TextCreatorRowWidth, 180);
  label.frame = NSMakeRect(ICInspectorLabelInset, 6, column - ICInspectorLabelInset - 6, ICInspectorTextHeight);
  [row addSubview:label];
  _name = [NSTextField textFieldWithString:_model.name];
  _name.delegate = self;
  _name.frame = NSMakeRect(column, 3, TextCreatorRowWidth - column - 12, 22);
  [row addSubview:_name];
  [self add:row];
  [self addGap];
}

- (void)controlTextDidChange:(NSNotification *)notification {
  _model.name = _name.stringValue;
}

- (void)addTypeRows {
  NSTextField *heading = TextCreatorHeading(@"Type");
  heading.frame = NSMakeRect(ICInspectorLabelInset, 0, TextCreatorRowWidth - ICInspectorLabelInset, 20);
  [self add:heading];
  ICFontRow *font = [[ICFontRow alloc] initWithLabel:@"Font" catalog:ICFontCatalog.installed];
  font.frame = NSMakeRect(0, 0, TextCreatorRowWidth, NSHeight(font.frame));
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
  [self slider:@"Line Spacing" minimum:-0.5 maximum:2 format:@"%.2f" value:_model.lineSpacing
        change:^(TextCreatorModel *m, double v) { m.lineSpacing = v; }];
  [self slider:@"Tracking" minimum:-20 maximum:100 format:@"%.0f%%" value:_model.tracking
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
  row.frame = NSMakeRect(0, 0, TextCreatorRowWidth, NSHeight(row.frame));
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

- (void)addEffectRows {
  [self switchNamed:@"Outline" value:_model.outline.on change:^(TextCreatorModel *m, BOOL on) { TextOutlineLook o = m.outline; o.on = on; m.outline = o; }];
  [self colour:@"Color" value:_model.outline.colour change:^(TextCreatorModel *m, TextColour c) { TextOutlineLook o = m.outline; o.colour = c; m.outline = o; }];
  [self slider:@"Width" minimum:0 maximum:0.3 format:@"%.2f" value:_model.outline.width
        change:^(TextCreatorModel *m, double v) { TextOutlineLook o = m.outline; o.width = v; m.outline = o; }];
  [self addGap];
  [self switchNamed:@"Drop Shadow" value:_model.shadow.on change:^(TextCreatorModel *m, BOOL on) { TextShadowLook s = m.shadow; s.on = on; m.shadow = s; }];
  [self colour:@"Color" value:_model.shadow.colour change:^(TextCreatorModel *m, TextColour c) { TextShadowLook s = m.shadow; s.colour = c; m.shadow = s; }];
  [self slider:@"Distance" minimum:0 maximum:0.5 format:@"%.2f" value:_model.shadow.distance
        change:^(TextCreatorModel *m, double v) { TextShadowLook s = m.shadow; s.distance = v; m.shadow = s; }];
  [self slider:@"Softness" minimum:0 maximum:0.6 format:@"%.2f" value:_model.shadow.softness
        change:^(TextCreatorModel *m, double v) { TextShadowLook s = m.shadow; s.softness = v; m.shadow = s; }];
  [self slider:@"Angle" minimum:0 maximum:360 format:@"%.0f°" value:_model.shadow.angle
        change:^(TextCreatorModel *m, double v) { TextShadowLook s = m.shadow; s.angle = v; m.shadow = s; }];
  [self addGap];
  [self switchNamed:@"Glow" value:_model.glow.on change:^(TextCreatorModel *m, BOOL on) { TextGlowLook g = m.glow; g.on = on; m.glow = g; }];
  [self colour:@"Color" value:_model.glow.colour change:^(TextCreatorModel *m, TextColour c) { TextGlowLook g = m.glow; g.colour = c; m.glow = g; }];
  [self slider:@"Radius" minimum:0 maximum:1 format:@"%.2f" value:_model.glow.radius
        change:^(TextCreatorModel *m, double v) { TextGlowLook g = m.glow; g.radius = v; m.glow = g; }];
  [self addGap];
  [self addBackgroundRows];
}

- (void)addBackgroundRows {
  [self switchNamed:@"Background" value:_model.background.on change:^(TextCreatorModel *m, BOOL on) { TextBackgroundLook b = m.background; b.on = on; m.background = b; }];
  TextCreatorPopUp *shape = [[TextCreatorPopUp alloc] initWithLabel:@"Shape" items:@[ @"Block", @"Lines" ]];
  shape.selection = _model.background.shape == TextBackgroundLines ? @"Lines" : @"Block";
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  shape.onChange = ^(NSString *selection) {
    TextBackgroundLook b = model.background;
    b.shape = [selection isEqualToString:@"Lines"] ? TextBackgroundLines : TextBackgroundBlock;
    model.background = b;
    [weakSelf changed];
  };
  [self add:shape];
  [self colour:@"Color" value:_model.background.colour change:^(TextCreatorModel *m, TextColour c) { TextBackgroundLook b = m.background; b.colour = c; m.background = b; }];
  [self slider:@"Padding" minimum:0 maximum:1 format:@"%.2f" value:_model.background.padding
        change:^(TextCreatorModel *m, double v) { TextBackgroundLook b = m.background; b.padding = v; m.background = b; }];
  [self slider:@"Corners" minimum:0 maximum:1 format:@"%.2f" value:_model.background.radius
        change:^(TextCreatorModel *m, double v) { TextBackgroundLook b = m.background; b.radius = v; m.background = b; }];
  [self addGap];
}

- (void)addMotionRows {
  NSTextField *heading = TextCreatorHeading(@"Motion");
  heading.frame = NSMakeRect(ICInspectorLabelInset, 0, TextCreatorRowWidth - ICInspectorLabelInset, 20);
  [self add:heading];
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = _model;
  for (int out = 0; out < 2; ++out) {
    TextCreatorPopUp *row = [[TextCreatorPopUp alloc] initWithLabel:out ? @"Out" : @"In"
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
