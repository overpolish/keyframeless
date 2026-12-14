/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorModel.h"

@implementation TextCreatorModel {
  // The style a paste replaced, until the paste is undone or changed.
  TextTemplate *_beforePaste;
}

- (instancetype)initWithTemplate:(TextTemplate *)textTemplate {
  if ((self = [super init])) {
    _name = [textTemplate.name copy];
    _layers = [NSMutableArray array];
    [self takeStyleOf:textTemplate];
  }
  return self;
}

- (void)takeStyleOf:(TextTemplate *)textTemplate {
  _fontName = [textTemplate.fontName copy];
  _textColour = textTemplate.textColour;
  _alignment = textTemplate.alignment;
  _anchor = textTemplate.anchor;
  _lineSpacing = textTemplate.lineSpacing;
  _tracking = textTemplate.tracking;
  TextLook *look = textTemplate.look;
  _allCaps = look.allCaps;
  TextAccent *accent = look.accent;
  _accentOn = accent != nil;
  _accentFontName = [accent.fontName ?: @"InstrumentSerif-Italic" copy];
  _accentScale = accent ? accent.scale : 1.2;
  _accentColoured = accent.coloured;
  _accentColour = accent ? accent.colour : (TextColour){1, 0.84, 0.04, 1};
  _arrangement = look.arrangement;
  _step = look.step > 0 ? look.step : 1;
  TextWords *words = look.words;
  _revealWords = words.reveal;
  _visibleWords = words.visible;
  _saidColoured = words.coloured;
  _saidColour = words.coloured ? words.colour : (TextColour){1, 0.839, 0.039, 1};
  [_layers removeAllObjects];
  for (TextLayer *layer in look.layers) [_layers addObject:[layer copy]];
  _inPhase = look.motion.in;
  _wordsPhase = look.motion.words;
  _holdPhase = look.motion.hold;
  _outPhase = look.motion.out;
  _motionBlur = look.motionBlur;
}

- (void)pasteStyleOf:(TextTemplate *)textTemplate {
  _beforePaste = [self templateWithIdentifier:@"before-paste" number:1];
  [self takeStyleOf:textTemplate];
}

- (BOOL)canUndoPaste {
  return _beforePaste != nil;
}

- (void)undoPaste {
  if (!_beforePaste) return;
  [self takeStyleOf:_beforePaste];
  _beforePaste = nil;
}

- (void)forgetPaste {
  _beforePaste = nil;
}

- (TextTemplate *)templateWithIdentifier:(NSString *)identifier number:(NSInteger)number {
  TextAccent *accent = self.accentOn ? [[TextAccent alloc] initWithFontName:self.accentFontName
                                                                      scale:self.accentScale
                                                                   coloured:self.accentColoured
                                                                     colour:self.accentColour]
                                     : nil;
  TextLook *look = [[TextLook alloc] initWithAllCaps:self.allCaps
                                              accent:accent
                                         arrangement:self.arrangement
                                                step:self.step
                                               words:[[TextWords alloc] initWithReveal:self.revealWords
                                                                               visible:self.visibleWords
                                                                              coloured:self.saidColoured
                                                                                colour:self.saidColour]
                                              layers:self.layers
                                              motion:[[TextMotion alloc] initWithIn:self.inPhase
                                                                                words:self.wordsPhase
                                                                                 hold:self.holdPhase
                                                                                  out:self.outPhase]
                                          motionBlur:self.motionBlur];
  return [[TextTemplate alloc] initWithIdentifier:identifier
                                           number:number
                                             name:self.name.length ? self.name : @"Untitled"
                                          summary:@""
                                         fontName:self.fontName
                                       textColour:self.textColour
                                        alignment:self.alignment
                                           anchor:self.anchor
                                      lineSpacing:self.lineSpacing
                                         tracking:self.tracking
                                             look:look];
}

- (void)addLayer:(TextLayer *)layer {
  if (self.layers.count >= TextLookLayerLimit) return;
  if ([layer.shader isEqualToString:@"background"]) {
    [self.layers insertObject:layer atIndex:0];
  } else if ([layer.shader isEqualToString:@"face"]) {
    [self.layers addObject:layer];
  } else {
    NSUInteger face = [self.layers indexOfObjectWithOptions:NSEnumerationReverse
                                                passingTest:^BOOL(TextLayer *each, NSUInteger __unused i, BOOL *__unused stop) {
                                                  return [each.shader isEqualToString:@"face"];
                                                }];
    [self.layers insertObject:layer atIndex:face == NSNotFound ? self.layers.count : face];
  }
}

- (void)moveLayerAtIndex:(NSUInteger)index forward:(BOOL)forward {
  NSUInteger target = forward ? index + 1 : index - 1;
  if (index >= self.layers.count || (!forward && index == 0) || target >= self.layers.count) return;
  [self.layers exchangeObjectAtIndex:index withObjectAtIndex:target];
}

@end

NSString *TextNewTemplateIdentifier(NSString *name) {
  NSMutableString *slug = [NSMutableString string];
  for (NSUInteger i = 0; i < name.length; ++i) {
    unichar c = [name.lowercaseString characterAtIndex:i];
    BOOL keep = (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9');
    if (keep)
      [slug appendFormat:@"%C", c];
    else if (slug.length && ![slug hasSuffix:@"-"])
      [slug appendString:@"-"];
  }
  while ([slug hasSuffix:@"-"]) [slug deleteCharactersInRange:NSMakeRange(slug.length - 1, 1)];
  return [NSString stringWithFormat:@"%@-%04x", slug.length ? slug : @"template", arc4random_uniform(0x10000)];
}

// The bundled templates keep the numbers below 1000.
NSInteger TextNewTemplateNumber(void) {
  return 1000 + (NSInteger)arc4random_uniform(INT32_MAX - 1000);
}
