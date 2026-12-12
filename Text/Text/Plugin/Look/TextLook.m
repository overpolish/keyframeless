/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLook.h"

@implementation TextAccent

- (instancetype)initWithFontName:(NSString *)fontName scale:(CGFloat)scale coloured:(BOOL)coloured colour:(TextColour)colour {
  if ((self = [super init])) {
    _fontName = [fontName copy];
    _scale = scale;
    _coloured = coloured;
    _colour = colour;
  }
  return self;
}

- (id)copyWithZone:(NSZone *)zone {
  return self;
}

@end

@implementation TextLook

- (instancetype)initWithAllCaps:(BOOL)allCaps
                         accent:(TextAccent *)accent
                    arrangement:(TextArrangement)arrangement
                           step:(CGFloat)step
                         layers:(NSArray<TextLayer *> *)layers
                         motion:(TextMotion *)motion {
  if ((self = [super init])) {
    _allCaps = allCaps;
    _accent = accent;
    _arrangement = arrangement;
    _step = step;
    NSMutableArray<TextLayer *> *copies = [NSMutableArray array];
    for (TextLayer *layer in layers) {
      if (copies.count == TextLookLayerLimit) break;
      [copies addObject:[layer copy]];
    }
    _layers = copies;
    _motion = motion;
  }
  return self;
}

+ (instancetype)plain {
  return [[self alloc] initWithAllCaps:NO
                                accent:nil
                           arrangement:TextArrangementLines
                                  step:0
                                layers:@[ [TextLayer layerOfKind:TextLayerFace] ]
                                motion:[TextMotion still]];
}

- (CGFloat)outlineWidth {
  CGFloat width = 0;
  for (TextLayer *layer in self.layers)
    if (layer.kind == TextLayerOutline) width = MAX(width, layer.width);
  return width;
}

- (CGFloat)reach {
  CGFloat outline = self.outlineWidth, reach = 0;
  for (TextLayer *layer in self.layers) reach = MAX(reach, [layer reachWithOutline:outline]);
  return reach;
}

@end
