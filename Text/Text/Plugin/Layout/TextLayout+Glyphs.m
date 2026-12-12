/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayout_Private.h"

@implementation TextLayout (Glyphs)

- (NSArray<TextWord *> *)words {
  NSMutableArray<TextWord *> *words = [NSMutableArray array];
  for (TextLine *line in self.lines) [words addObjectsFromArray:line.words];
  return words;
}

// Which word each character belongs to, NSNotFound between words.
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

// Glyphs are drawn in spans that share a word, each span under its word's
// transform, from the run's own positions relative to the line's baseline.
- (void)drawGlyphs:(TextGlyphs)which
         inContext:(CGContextRef)context
        transforms:(const CGAffineTransform *)transforms
            alphas:(const CGFloat *)alphas
             alpha:(CGFloat)alpha {
  NSArray<TextWord *> *words = self.words;
  NSMutableData *map = [self wordIndexOfCharacters:words];
  const NSUInteger *wordOf = map.bytes;
  NSUInteger length = self.text.length;
  CGContextSetTextMatrix(context, CGAffineTransformIdentity);
  for (TextLine *line in self.lines) {
    for (id runObject in (__bridge NSArray *)CTLineGetGlyphRuns(line.line)) {
      CTRunRef run = (__bridge CTRunRef)runObject;
      CFIndex count = CTRunGetGlyphCount(run);
      if (!count) continue;
      CTFontRef font = (__bridge CTFontRef)[(__bridge NSDictionary *)CTRunGetAttributes(run)
          objectForKey:(__bridge NSString *)kCTFontAttributeName];
      if (!font) continue;
      NSMutableData *glyphs = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CGGlyph)];
      NSMutableData *positions = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CGPoint)];
      NSMutableData *indices = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CFIndex)];
      CTRunGetGlyphs(run, CFRangeMake(0, 0), glyphs.mutableBytes);
      CTRunGetPositions(run, CFRangeMake(0, 0), positions.mutableBytes);
      CTRunGetStringIndices(run, CFRangeMake(0, 0), indices.mutableBytes);
      const CFIndex *index = indices.bytes;
      for (CFIndex start = 0; start < count;) {
        NSUInteger word = (NSUInteger)index[start] < length ? wordOf[index[start]] : NSNotFound;
        CFIndex end = start + 1;
        while (end < count && ((NSUInteger)index[end] < length ? wordOf[index[end]] : NSNotFound) == word) ++end;
        // A run of one font is accented or not throughout, so its first
        // glyph decides.
        BOOL accented = [self isAccentedAtIndex:(NSUInteger)index[start]];
        if ((which == TextGlyphsAccented && !accented) || (which == TextGlyphsPlain && accented)) {
          start = end;
          continue;
        }
        BOOL moved = transforms && word != NSNotFound;
        CGFloat opacity = moved && alphas ? alphas[word] : alpha;
        if (opacity <= 0) {
          start = end;
          continue;
        }
        CGContextSaveGState(context);
        if (moved) CGContextConcatCTM(context, transforms[word]);
        CGContextSetAlpha(context, opacity);
        CGContextTranslateCTM(context, line.baseline.x, line.baseline.y);
        CTFontDrawGlyphs(font, (const CGGlyph *)glyphs.bytes + start, (const CGPoint *)positions.bytes + start,
                         (size_t)(end - start), context);
        CGContextRestoreGState(context);
        start = end;
      }
    }
  }
}

- (void)enumerateGlyphsUsingBlock:(void (^)(NSUInteger, NSString *, CTFontRef, CGGlyph, CGPoint))block {
  NSArray<TextWord *> *words = self.words;
  NSMutableData *map = [self wordIndexOfCharacters:words];
  const NSUInteger *wordOf = map.bytes;
  NSString *text = self.text;
  NSUInteger length = text.length;
  for (TextLine *line in self.lines) {
    for (id runObject in (__bridge NSArray *)CTLineGetGlyphRuns(line.line)) {
      CTRunRef run = (__bridge CTRunRef)runObject;
      CFIndex count = CTRunGetGlyphCount(run);
      CTFontRef font = (__bridge CTFontRef)[(__bridge NSDictionary *)CTRunGetAttributes(run)
          objectForKey:(__bridge NSString *)kCTFontAttributeName];
      if (!count || !font) continue;
      NSMutableData *positions = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CGPoint)];
      NSMutableData *indices = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CFIndex)];
      NSMutableData *glyphs = [NSMutableData dataWithLength:(NSUInteger)count * sizeof(CGGlyph)];
      CTRunGetPositions(run, CFRangeMake(0, 0), positions.mutableBytes);
      CTRunGetStringIndices(run, CFRangeMake(0, 0), indices.mutableBytes);
      CTRunGetGlyphs(run, CFRangeMake(0, 0), glyphs.mutableBytes);
      const CGPoint *position = positions.bytes;
      const CFIndex *index = indices.bytes;
      const CGGlyph *glyph = glyphs.bytes;
      for (CFIndex i = 0; i < count; ++i) {
        NSUInteger at = (NSUInteger)index[i];
        if (at >= length) continue;
        NSString *characters = [text substringWithRange:[text rangeOfComposedCharacterSequenceAtIndex:at]];
        block(wordOf[at], characters, font, glyph[i],
              CGPointMake(line.baseline.x + position[i].x, line.baseline.y + position[i].y));
      }
    }
  }
}

@end
