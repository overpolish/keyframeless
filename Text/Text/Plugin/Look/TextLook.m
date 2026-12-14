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
                         motion:(TextMotion *)motion
                     motionBlur:(TextMotionBlur)motionBlur {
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
    _motionBlur = motionBlur;
  }
  return self;
}

+ (instancetype)plain {
  return [[self alloc] initWithAllCaps:NO
                                accent:nil
                           arrangement:TextArrangementLines
                                  step:0
                                 words:[TextWords none]
                                layers:@[ [TextLayer layerWithShader:@"face"] ]
                                motion:[TextMotion still]
                            motionBlur:TextMotionBlurBlend];
}

- (instancetype)lookWithLayers:(NSArray<TextLayer *> *)layers {
  return [[TextLook alloc] initWithAllCaps:self.allCaps
                                    accent:self.accent
                               arrangement:self.arrangement
                                      step:self.step
                                     words:self.words
                                    layers:layers
                                    motion:self.motion
                                motionBlur:self.motionBlur];
}

- (instancetype)lookRevealingWords:(BOOL)reveal {
  TextWords *words = self.words;
  if (words.reveal == reveal) return self;
  return [[TextLook alloc] initWithAllCaps:self.allCaps
                                    accent:self.accent
                               arrangement:self.arrangement
                                      step:self.step
                                     words:[[TextWords alloc] initWithReveal:reveal
                                                                     visible:words.visible
                                                                    coloured:words.coloured
                                                                      colour:words.colour]
                                    layers:self.layers
                                    motion:self.motion
                                motionBlur:self.motionBlur];
}

- (CGFloat)outlineWidth {
  CGFloat width = 0;
  for (TextLayer *layer in self.layers)
    if ([layer.shader isEqualToString:@"outline"]) width = MAX(width, [layer valueNamed:@"uWidth" fallback:0].x);
  return width;
}

- (CGFloat)boxPadding {
  CGFloat padding = 0;
  for (TextLayer *layer in self.layers)
    for (SSParameter *parameter in layer.parameters)
      if (parameter.attributes[@"pads"]) padding = MAX(padding, [layer valueForParameter:parameter].x);
  return padding;
}

- (double)introDuration {
  double intro = 0;
  for (TextLayer *layer in self.layers)
    for (SSParameter *parameter in layer.parameters)
      if (parameter.attributes[@"intro"]) intro = MAX(intro, [layer valueForParameter:parameter].x);
  return intro;
}

- (double)inDuration {
  double longest = self.motion.in.duration;
  for (TextLayer *layer in self.layers) longest = MAX(longest, layer.motion.inDuration);
  return longest;
}

- (BOOL)hasWordByWordMotion {
  if (!self.motion.words.isEmpty) return YES;
  for (TextLayer *layer in self.layers)
    if (layer.motion.words.count) return YES;
  return NO;
}

- (double)outDuration {
  double longest = self.motion.out.duration;
  for (TextLayer *layer in self.layers) longest = MAX(longest, layer.motion.outDuration);
  return longest;
}

- (BOOL)followsSpeech {
  TextWords *words = self.words;
  if (words.reveal || words.visible || words.coloured) return YES;
  // A shader that reads where the said word is, or its shapes, follows it.
  // The face only colours a said word when the look gives it a colour, which
  // the words settings already cover.
  NSArray<NSString *> *names = @[
    @"iHasSaid", @"iSaidFrom", @"iSaidTo", @"iSaidLine", @"iSaidSince", @"iSaidOpacity", @"saidSlide", @"saidCross",
    @"saidFade", @"saidSteps", @"saidRest",
    @"saidDistance", @"saidNearOpacity", @"previousDistance", @"previousNearOpacity"
  ];
  for (TextLayer *layer in self.layers)
    for (NSString *name in names)
      if ([layer.source rangeOfString:name].location != NSNotFound) return YES;
  return NO;
}

@end
