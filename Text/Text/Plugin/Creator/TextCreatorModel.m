/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorModel.h"

@implementation TextCreatorModel

- (instancetype)initWithTemplate:(TextTemplate *)textTemplate {
  if ((self = [super init])) {
    _name = [textTemplate.name copy];
    _fontName = [textTemplate.fontName copy];
    _textColour = textTemplate.textColour;
    _alignment = textTemplate.alignment;
    _anchor = textTemplate.anchor;
    _lineSpacing = textTemplate.lineSpacing;
    _tracking = textTemplate.tracking;
    TextLook *look = textTemplate.look;
    _allCaps = look.allCaps;
    _outline = look.outline;
    _shadow = look.shadow;
    _glow = look.glow;
    _background = look.background;
    _inPhase = look.motion.in;
    _outPhase = look.motion.out;
  }
  return self;
}

- (TextTemplate *)templateWithIdentifier:(NSString *)identifier number:(NSInteger)number {
  TextLook *look = [[TextLook alloc] initWithAllCaps:self.allCaps
                                             outline:self.outline
                                              shadow:self.shadow
                                                glow:self.glow
                                          background:self.background
                                              motion:[[TextMotion alloc] initWithIn:self.inPhase out:self.outPhase]];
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
