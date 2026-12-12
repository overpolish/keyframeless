/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorPanel_Private.h"

@import InspectorControls;

#import "TextShaderLibrary.h"

// A new layer of one's own starts from a shader that passes the layers below
// through, with one control to show how controls are declared.
static NSString *const TextNewShaderSource =
    @"// #float label=\"Amount\" min=0 max=1 default=1\n"
     "uniform float uAmount;\n"
     "\n"
     "void mainImage(out vec4 fragColor, in vec2 fragCoord) {\n"
     "  vec4 under = below(fragCoord);\n"
     "  fragColor = under * uAmount;\n"
     "}\n";

static NSString *const TextNewShaderTitle = @"New Shader";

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
  TextCreatorModel *model = self.model;
  for (NSUInteger index = layers.count; index-- > 0;) {
    TextLayer *layer = layers[index];
    ICListItemHeading *title = [[ICListItemHeading alloc] initWithTitle:layer.title
                                                          canMoveForward:index + 1 < layers.count
                                                             canMoveBack:index > 0];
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
  TextShaderLibrary *library = TextShaderLibrary.shared;
  NSMutableArray<NSString *> *titles = [NSMutableArray array];
  for (NSString *identifier in library.identifiers) [titles addObject:[library titleForShader:identifier]];
  [titles addObject:TextNewShaderTitle];
  ICPopUpRow *add = [[ICPopUpRow alloc] initWithLabel:@"Add Layer" items:titles];
  add.selection = @"Choose…";
  add.onChange = ^(NSString *selection) {
    NSUInteger index = [titles indexOfObject:selection];
    if (index == NSNotFound) return;
    [model addLayer:index < library.identifiers.count ? [TextLayer layerWithShader:library.identifiers[index]]
                                                      : [TextLayer layerWithSource:TextNewShaderSource]];
    [weakSelf structureChanged];
  };
  [self add:add];
  [self addGap];
}

// One row per control the layer's shader declares, then Edit Code.
- (void)addRowsForLayer:(TextLayer *)layer {
  for (SSParameter *parameter in layer.parameters) {
    simd_float4 value = [layer valueForParameter:parameter];
    switch (parameter.kind) {
    case SSParameterFloat:
    case SSParameterInt: {
      [self slider:parameter.label
           minimum:parameter.minimum
           maximum:parameter.maximum
            suffix:@""
            digits:parameter.kind == SSParameterInt ? 0 : 2
             value:value.x
            change:^(TextCreatorModel *m, double v) { [layer setValue:(simd_float4){(float)v, 0, 0, 0} forParameter:parameter]; }];
      break;
    }
    case SSParameterBool: {
      [self switchNamed:parameter.label
                  value:value.x > 0.5f
                 change:^(TextCreatorModel *m, BOOL on) { [layer setValue:(simd_float4){on ? 1 : 0, 0, 0, 0} forParameter:parameter]; }];
      break;
    }
    case SSParameterColor: {
      [self colour:parameter.label
             value:(TextColour){value.x, value.y, value.z, value.w}
            change:^(TextCreatorModel *m, TextColour c) {
              [layer setValue:(simd_float4){(float)c.red, (float)c.green, (float)c.blue, (float)c.alpha} forParameter:parameter];
            }];
      break;
    }
    case SSParameterPoint: {
      // A point is in ems from the text box's centre; its on-screen handle
      // in the viewer is the usual way to move it.
      float reach = MAX(fabsf(value.x), fabsf(value.y)) > 4 ? 12 : 4;
      [self slider:[parameter.label stringByAppendingString:@" X"]
           minimum:-reach
           maximum:reach
            suffix:@""
            digits:2
             value:value.x
            change:^(TextCreatorModel *m, double v) {
              simd_float4 now = [layer valueForParameter:parameter];
              [layer setValue:(simd_float4){(float)v, now.y, 0, 0} forParameter:parameter];
            }];
      [self slider:[parameter.label stringByAppendingString:@" Y"]
           minimum:-reach
           maximum:reach
            suffix:@""
            digits:2
             value:value.y
            change:^(TextCreatorModel *m, double v) {
              simd_float4 now = [layer valueForParameter:parameter];
              [layer setValue:(simd_float4){now.x, (float)v, 0, 0} forParameter:parameter];
            }];
      break;
    }
    }
  }
  ICButtonRow *code = [[ICButtonRow alloc] initWithLabel:@"" title:@"Edit Code…"];
  __weak TextCreatorPanel *weakSelf = self;
  code.onPress = ^{
    TextCreatorPanel *panel = weakSelf;
    if (panel.onEditCode) panel.onEditCode(layer);
  };
  [self add:code];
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
