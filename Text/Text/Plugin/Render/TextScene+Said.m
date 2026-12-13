/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextScene_Private.h"

@implementation TextScene (Said)

// The type size of word `index`, so an accented word's marks grow with it.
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

// A mark slides and stretches from the word before while the two share a
// line, and crosses over to a word on another line, fading out on the one and
// in on the other. It moves and fades with the said word, so a word that
// comes on as it is said brings its mark.
- (TextSaidGeometry)saidGeometry {
  TextSaid said = self.said;
  TextSaidGeometry geometry = {NO, CGRectZero, CGRectZero, 0, 0, 0, 0, 1, 1, 0, 0, 1, 0, CGAffineTransformIdentity};
  if (said.word == NSNotFound) return geometry;
  NSUInteger to = said.word;
  BOOL slides = to > 0 && [self lineOfWord:to - 1] == [self lineOfWord:to], crosses = to > 0 && !slides;
  NSUInteger from = to > 0 ? to - 1 : to;
  double opened = said.since - self.state.timing.exposure;
  const CGAffineTransform *transforms = _transforms.bytes;
  const CGFloat *alphas = _alphas.bytes;
  geometry.said = YES;
  geometry.from = _words[from].bounds;
  geometry.to = _words[to].bounds;
  geometry.fromBaseline = [self lineOfWord:from].baseline.y;
  geometry.toBaseline = [self lineOfWord:to].baseline.y;
  geometry.fromEm = [self emOfWord:from];
  geometry.toEm = [self emOfWord:to];
  geometry.slide = slides ? TextSaidSlideAt(said.since) : crosses ? 0 : 1;
  geometry.slideOpened = slides ? TextSaidSlideAt(opened) : geometry.slide;
  geometry.cross = crosses ? TextSaidCrossAt(said.since) : 0;
  geometry.crossOpened = crosses ? TextSaidCrossAt(opened) : 0;
  geometry.fade = to > 0 ? TextSaidFadeAt(said.since) : 1;
  geometry.opacity = alphas[to];
  geometry.transform = CGAffineTransformConcat(transforms[to], self.wholeTransform);
  return geometry;
}

@end
