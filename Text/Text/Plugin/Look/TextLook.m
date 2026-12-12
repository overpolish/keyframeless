/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLook.h"

@implementation TextLook

- (instancetype)initWithAllCaps:(BOOL)allCaps layers:(NSArray<TextLayer *> *)layers motion:(TextMotion *)motion {
  if ((self = [super init])) {
    _allCaps = allCaps;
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
  return [[self alloc] initWithAllCaps:NO layers:@[ [TextLayer layerOfKind:TextLayerFace] ] motion:[TextMotion still]];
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
