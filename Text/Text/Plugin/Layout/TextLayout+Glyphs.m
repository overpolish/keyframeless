/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayout_Private.h"

@implementation TextCharacter

- (instancetype)initWithRange:(NSRange)range bounds:(CGRect)bounds word:(NSUInteger)word {
  if ((self = [super init])) {
    _range = range;
    _bounds = bounds;
    _word = word;
  }
  return self;
}

@end

// One run's glyphs, their baseline positions, advances and characters.
typedef struct {
  CTFontRef font;
  CFIndex count;
  const CGGlyph *glyphs;
  const CGPoint *positions;
  const CGSize *advances;
  const CFIndex *indices;
} TextRunGlyphs;

// Calls `block` with every run of every line, its glyphs read out.
static void TextEachRun(NSArray<TextLine *> *lines, void (^block)(TextLine *line, TextRunGlyphs run)) {
  for (TextLine *line in lines) {
    for (id runObject in (__bridge NSArray *)CTLineGetGlyphRuns(line.line)) {
      CTRunRef run = (__bridge CTRunRef)runObject;
      CFIndex count = CTRunGetGlyphCount(run);
      CTFontRef font = (__bridge CTFontRef)[(__bridge NSDictionary *)CTRunGetAttributes(run)
          objectForKey:(__bridge NSString *)kCTFontAttributeName];
      if (!count || !font) continue;
      NSMutableData *glyphs = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CGGlyph)];
      NSMutableData *positions = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CGPoint)];
      NSMutableData *advances = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CGSize)];
      NSMutableData *indices = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CFIndex)];
      CTRunGetGlyphs(run, CFRangeMake(0, 0), glyphs.mutableBytes);
      CTRunGetPositions(run, CFRangeMake(0, 0), positions.mutableBytes);
      CTRunGetAdvances(run, CFRangeMake(0, 0), advances.mutableBytes);
      CTRunGetStringIndices(run, CFRangeMake(0, 0), indices.mutableBytes);
      block(line, (TextRunGlyphs){font, count, glyphs.bytes, positions.bytes, advances.bytes, indices.bytes});
    }
  }
}

@implementation TextLayout (Glyphs)

- (NSArray<TextWord *> *)words {
  NSMutableArray<TextWord *> *words = [NSMutableArray array];
  for (TextLine *line in self.lines) [words addObjectsFromArray:line.words];
  return words;
}

// Which word each character of the text belongs to, NSNotFound between words.
- (NSMutableData *)wordIndexOfCharacters:(NSArray<TextWord *> *)words {
  NSUInteger length = self.text.length;
  NSMutableData *map = [NSMutableData dataWithLength:MAX(length, (NSUInteger)1) * sizeof(NSUInteger)];
  NSUInteger *index = map.mutableBytes;
  for (NSUInteger i = 0; i < length; ++i) index[i] = NSNotFound;
  [words enumerateObjectsUsingBlock:^(TextWord *word, NSUInteger w, BOOL *__unused stop) {
    for (NSUInteger i = word.range.location; i < NSMaxRange(word.range) && i < length; ++i) index[i] = w;
  }];
  return map;
}

// A character is the glyphs of one composed character sequence, so accents
// stay on their letter, and a ligature, whose later letters have no glyph of
// their own, is the character of its first.
- (NSArray<TextCharacter *> *)characters {
  NSMutableData *map = [self wordIndexOfCharacters:self.words];
  const NSUInteger *wordOf = map.bytes;
  NSString *text = self.text;
  NSUInteger length = text.length;
  NSMutableArray<TextCharacter *> *characters = [NSMutableArray array];
  TextEachRun(self.lines, ^(TextLine *line, TextRunGlyphs run) {
    for (CFIndex i = 0; i < run.count; ++i) {
      NSUInteger at = (NSUInteger)run.indices[i];
      if (at >= length || wordOf[at] == NSNotFound) continue;
      NSRange range = [text rangeOfComposedCharacterSequenceAtIndex:at];
      CGRect box = CGRectMake(line.baseline.x + run.positions[i].x, CGRectGetMinY(line.bounds), MAX(run.advances[i].width, 0),
                              CGRectGetHeight(line.bounds));
      TextCharacter *last = characters.lastObject;
      if (last && NSEqualRanges(last.range, range)) {
        [characters replaceObjectAtIndex:characters.count - 1
                              withObject:[[TextCharacter alloc] initWithRange:range
                                                                       bounds:CGRectUnion(last.bounds, box)
                                                                         word:last.word]];
      } else {
        [characters addObject:[[TextCharacter alloc] initWithRange:range bounds:box word:wordOf[at]]];
      }
    }
  });
  return characters;
}

// Which character each character of the text is drawn as, NSNotFound between
// words.
static NSMutableData *TextCharacterIndexOf(NSArray<TextCharacter *> *characters, NSUInteger length) {
  NSMutableData *map = [NSMutableData dataWithLength:MAX(length, (NSUInteger)1) * sizeof(NSUInteger)];
  NSUInteger *index = map.mutableBytes;
  for (NSUInteger i = 0; i < length; ++i) index[i] = NSNotFound;
  [characters enumerateObjectsUsingBlock:^(TextCharacter *character, NSUInteger c, BOOL *__unused stop) {
    for (NSUInteger i = character.range.location; i < NSMaxRange(character.range) && i < length; ++i) index[i] = c;
  }];
  return map;
}

// Glyphs are drawn in spans that share a piece, a word or a character, each
// span under its piece's transform, from the run's own positions relative to
// the line's baseline.
- (void)drawGlyphs:(TextGlyphs)which
         inContext:(CGContextRef)context
            pieces:(const NSUInteger *)pieceOf
        transforms:(const CGAffineTransform *)transforms
            alphas:(const CGFloat *)alphas
             alpha:(CGFloat)alpha {
  NSUInteger length = self.text.length;
  CGContextSetTextMatrix(context, CGAffineTransformIdentity);
  TextEachRun(self.lines, ^(TextLine *line, TextRunGlyphs run) {
    for (CFIndex start = 0; start < run.count;) {
      NSUInteger piece = (NSUInteger)run.indices[start] < length ? pieceOf[run.indices[start]] : NSNotFound;
      CFIndex end = start + 1;
      while (end < run.count && ((NSUInteger)run.indices[end] < length ? pieceOf[run.indices[end]] : NSNotFound) == piece) ++end;
      // A run of one font is accented or not throughout, so its first
      // glyph decides.
      BOOL accented = [self isAccentedAtIndex:(NSUInteger)run.indices[start]];
      BOOL moved = transforms && piece != NSNotFound;
      CGFloat opacity = moved && alphas ? alphas[piece] : alpha;
      if (!((which == TextGlyphsAccented && !accented) || (which == TextGlyphsPlain && accented)) && opacity > 0) {
        CGContextSaveGState(context);
        if (moved) CGContextConcatCTM(context, transforms[piece]);
        CGContextSetAlpha(context, opacity);
        CGContextTranslateCTM(context, line.baseline.x, line.baseline.y);
        CTFontDrawGlyphs(run.font, run.glyphs + start, run.positions + start, (size_t)(end - start), context);
        CGContextRestoreGState(context);
      }
      start = end;
    }
  });
}

- (void)drawGlyphs:(TextGlyphs)which
         inContext:(CGContextRef)context
        transforms:(const CGAffineTransform *)transforms
            alphas:(const CGFloat *)alphas
             alpha:(CGFloat)alpha {
  NSMutableData *map = [self wordIndexOfCharacters:self.words];
  [self drawGlyphs:which inContext:context pieces:map.bytes transforms:transforms alphas:alphas alpha:alpha];
}

- (void)drawGlyphs:(TextGlyphs)which
         inContext:(CGContextRef)context
        characters:(NSArray<TextCharacter *> *)characters
        transforms:(const CGAffineTransform *)transforms
            alphas:(const CGFloat *)alphas
             alpha:(CGFloat)alpha {
  NSMutableData *map = TextCharacterIndexOf(characters, self.text.length);
  [self drawGlyphs:which inContext:context pieces:map.bytes transforms:transforms alphas:alphas alpha:alpha];
}

- (void)enumerateGlyphsUsingBlock:(void (^)(NSUInteger, NSUInteger, NSString *, CTFontRef, CGGlyph, CGPoint))block {
  NSMutableData *words = [self wordIndexOfCharacters:self.words];
  NSString *text = self.text;
  NSUInteger length = text.length;
  NSMutableData *characters = TextCharacterIndexOf(self.characters, length);
  const NSUInteger *wordOf = words.bytes, *characterOf = characters.bytes;
  TextEachRun(self.lines, ^(TextLine *line, TextRunGlyphs run) {
    for (CFIndex i = 0; i < run.count; ++i) {
      NSUInteger at = (NSUInteger)run.indices[i];
      if (at >= length) continue;
      NSString *shown = [text substringWithRange:[text rangeOfComposedCharacterSequenceAtIndex:at]];
      block(wordOf[at], characterOf[at], shown, run.font, run.glyphs[i],
            CGPointMake(line.baseline.x + run.positions[i].x, line.baseline.y + run.positions[i].y));
    }
  });
}

@end
