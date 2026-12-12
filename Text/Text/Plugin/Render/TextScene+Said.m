/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextScene_Private.h"

@implementation TextScene (Said)

// The type size of word `index`, which an underline's lengths are measured
// in, so an accented word's line grows with it.
- (CGFloat)emOfWord:(NSUInteger)index {
  TextAccent *accent = self.state.look.accent;
  BOOL accented = accent && [self.layout isAccentedAtIndex:_words[index].range.location];
  return self.em * (accented ? accent.scale : 1);
}

- (TextLine *)lineOfWord:(NSUInteger)index {
  TextWord *word = _words[index];
  for (TextLine *line in self.layout.lines)
    if (NSLocationInRange(word.range.location, line.range)) return line;
  return self.layout.lines.lastObject;
}

// The mark's box under word `index` at rest, in frame space.
- (CGRect)mark:(TextPaintKind)kind layer:(TextLayer *)layer word:(NSUInteger)index {
  CGRect bounds = _words[index].bounds;
  if (kind == TextPaintPill) {
    CGFloat padding = layer.padding * self.em;
    return CGRectInset(bounds, -padding, -padding);
  }
  CGFloat em = [self emOfWord:index], thickness = layer.width * em;
  CGFloat middle = [self lineOfWord:index].baseline.y - layer.distance * em;
  return CGRectMake(CGRectGetMinX(bounds), middle - thickness / 2, CGRectGetWidth(bounds), thickness);
}

static CGRect TextRectBetween(CGRect from, CGRect to, CGFloat progress) {
  return CGRectMake(from.origin.x + (to.origin.x - from.origin.x) * progress,
                    from.origin.y + (to.origin.y - from.origin.y) * progress,
                    from.size.width + (to.size.width - from.size.width) * progress,
                    from.size.height + (to.size.height - from.size.height) * progress);
}

// The mark slides and stretches from the word before while the two share a
// line, and moves at once to a word on another line. It moves and fades with
// the said word, so a word that comes on as it is said brings its mark.
- (void)paintSaidMark:(TextPaintKind)kind layer:(TextLayer *)layer inContext:(CGContextRef)context {
  TextSaid said = self.said;
  if (said.word == NSNotFound) return;
  CGRect rect = [self mark:kind layer:layer word:said.word];
  if (said.word > 0 && [self lineOfWord:said.word - 1] == [self lineOfWord:said.word])
    rect = TextRectBetween([self mark:kind layer:layer word:said.word - 1], rect, TextSaidSlideAt(said.since));
  if (CGRectIsEmpty(rect)) return;
  const CGAffineTransform *transforms = _transforms.bytes;
  const CGFloat *alphas = _alphas.bytes;
  CGContextConcatCTM(context, transforms[said.word]);
  CGContextSetAlpha(context, alphas[said.word]);
  CGFloat corner = kind == TextPaintPill ? layer.radius * self.em : CGRectGetHeight(rect) / 2;
  corner = MIN(corner, MIN(CGRectGetWidth(rect), CGRectGetHeight(rect)) / 2);
  CGPathRef path = CGPathCreateWithRoundedRect(rect, corner, corner, NULL);
  CGContextAddPath(context, path);
  CGPathRelease(path);
  CGContextFillPath(context);
}

@end
