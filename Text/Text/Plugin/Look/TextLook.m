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

@implementation TextWords

- (instancetype)initWithReveal:(BOOL)reveal visible:(NSUInteger)visible coloured:(BOOL)coloured colour:(TextColour)colour {
  if ((self = [super init])) {
    _reveal = reveal;
    _visible = MIN(visible, TextWordsVisibleLimit);
    _coloured = coloured;
    _colour = colour;
  }
  return self;
}

+ (instancetype)none {
  return [[self alloc] initWithReveal:NO visible:0 coloured:NO colour:(TextColour){1, 1, 1, 1}];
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
                          words:(TextWords *)words
                         layers:(NSArray<TextLayer *> *)layers
                         motion:(TextMotion *)motion {
  if ((self = [super init])) {
    _allCaps = allCaps;
    _accent = accent;
    _arrangement = arrangement;
    _step = step;
    _words = words;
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
                                 words:[TextWords none]
                                layers:@[ [TextLayer layerOfKind:TextLayerFace] ]
                                motion:[TextMotion still]];
}

- (CGFloat)outlineWidth {
  CGFloat width = 0;
  for (TextLayer *layer in self.layers)
    if (layer.kind == TextLayerOutline) width = MAX(width, layer.width);
  return width;
}

- (BOOL)followsSpeech {
  TextWords *words = self.words;
  if (words.reveal || words.visible || words.coloured) return YES;
  for (TextLayer *layer in self.layers)
    if (layer.kind == TextLayerPill || layer.kind == TextLayerUnderline || layer.kind == TextLayerWordGlow) return YES;
  return NO;
}

- (CGFloat)reach {
  CGFloat outline = self.outlineWidth, reach = 0;
  for (TextLayer *layer in self.layers) reach = MAX(reach, [layer reachWithOutline:outline]);
  return reach;
}

@end
