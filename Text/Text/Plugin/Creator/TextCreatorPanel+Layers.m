/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorPanel_Private.h"

@import InspectorControls;

@implementation TextCreatorPanel (Layers)

// The stack front first, as layers read in an editor, each under a heading
// that moves or removes it, then a pop-up that adds one. A change to the
// stack itself rebuilds the panel.
- (void)addLayerRows {
  NSTextField *heading = ICHeadingLabel(@"Layers");
  heading.frame = NSMakeRect(ICInspectorLabelInset, 0, TextCreatorPanelWidth - ICInspectorLabelInset, 20);
  [self add:heading];
  NSMutableArray<TextLayer *> *layers = self.model.layers;
  __weak TextCreatorPanel *weakSelf = self;
  for (NSUInteger index = layers.count; index-- > 0;) {
    TextLayer *layer = layers[index];
    ICListItemHeading *title =
        [[ICListItemHeading alloc] initWithTitle:TextLayerKindTitles()[layer.kind]
                                        canMoveForward:index + 1 < layers.count
                                           canMoveBack:index > 0];
    TextCreatorModel *model = self.model;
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
  // Kinds in the order they are most often added, faces last.
  NSArray<NSString *> *titles = TextLayerKindTitles();
  ICPopUpRow *add = [[ICPopUpRow alloc]
      initWithLabel:@"Add Layer"
              items:@[
                titles[TextLayerOutline], titles[TextLayerShadow], titles[TextLayerGlow], titles[TextLayerBackground],
                titles[TextLayerPill], titles[TextLayerUnderline], titles[TextLayerWordGlow], titles[TextLayerFace]
              ]];
  add.selection = @"Choose…";
  TextCreatorModel *model = self.model;
  add.onChange = ^(NSString *selection) {
    NSUInteger kind = [TextLayerKindTitles() indexOfObject:selection];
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
  case TextLayerGlow:
  case TextLayerWordGlow: {
    [self slider:@"Radius" minimum:0 maximum:1 suffix:@"" digits:2 value:layer.radius
          change:^(TextCreatorModel *m, double v) { layer.radius = v; }];
    break;
  }
  case TextLayerUnderline: {
    [self slider:@"Thickness" minimum:0 maximum:0.3 suffix:@"" digits:2 value:layer.width
          change:^(TextCreatorModel *m, double v) { layer.width = v; }];
    [self slider:@"Below" minimum:0 maximum:0.5 suffix:@"" digits:2 value:layer.distance
          change:^(TextCreatorModel *m, double v) { layer.distance = v; }];
    break;
  }
  case TextLayerBackground:
  case TextLayerPill: {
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

@end
