/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextSpeech.h"

double TextWordSaidAt(NSUInteger index, NSUInteger count, double span) {
  return count && span > 0 ? span * (double)index / (double)count : 0;
}

TextSaid TextSaidAt(double elapsed, NSUInteger count, double span) {
  if (!count) return (TextSaid){NSNotFound, 0};
  if (span <= 0) return (TextSaid){0, INFINITY};
  double each = span / (double)count;
  NSUInteger word = elapsed <= 0 ? 0 : (NSUInteger)MIN(floor(elapsed / each), (double)(count - 1));
  return (TextSaid){word, MAX(elapsed - each * (double)word, 0)};
}

CGFloat TextSaidSlideAt(double since) {
  double t = MIN(MAX(since / TextSaidSlide, 0), 1);
  return (CGFloat)(1 - pow(1 - t, 3));
}

CGFloat TextSaidFadeAt(double since) {
  return (CGFloat)MIN(MAX(since / TextSaidFade, 0), 1);
}
