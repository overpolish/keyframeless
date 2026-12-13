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

@implementation TextWordTimes

+ (instancetype)timesWithSeconds:(NSArray<NSNumber *> *)seconds words:(NSArray<NSNumber *> *)words {
  NSUInteger count = MIN(seconds.count, words.count);
  if (!count) return nil;
  NSMutableArray<NSNumber *> *order = [NSMutableArray array];
  for (NSUInteger i = 0; i < count; ++i) [order addObject:@(i)];
  [order sortUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
    return [seconds[a.unsignedIntegerValue] compare:seconds[b.unsignedIntegerValue]];
  }];
  TextWordTimes *times = [[self alloc] init];
  NSMutableArray<NSNumber *> *sortedSeconds = [NSMutableArray array], *sortedWords = [NSMutableArray array];
  for (NSNumber *i in order) {
    [sortedSeconds addObject:seconds[i.unsignedIntegerValue]];
    [sortedWords addObject:@(lround(MAX(words[i.unsignedIntegerValue].doubleValue, 0)))];
  }
  times->_seconds = sortedSeconds;
  times->_words = sortedWords;
  return times;
}

- (TextSaid)saidAt:(double)elapsed count:(NSUInteger)count {
  NSInteger last = -1;
  for (NSUInteger i = 0; i < self.seconds.count && self.seconds[i].doubleValue <= elapsed; ++i) last = (NSInteger)i;
  if (last < 0) return (TextSaid){NSNotFound, 0};
  NSInteger word = self.words[(NSUInteger)last].integerValue;
  if (word < 1 || (NSUInteger)word > count) return (TextSaid){NSNotFound, 0};
  NSInteger first = last;
  while (first > 0 && self.words[(NSUInteger)first - 1].integerValue == word) --first;
  return (TextSaid){(NSUInteger)word - 1, elapsed - self.seconds[(NSUInteger)first].doubleValue};
}

- (double)startOfWord:(NSUInteger)index {
  for (NSUInteger i = 0; i < self.words.count; ++i)
    if (self.words[i].unsignedIntegerValue == index + 1) return self.seconds[i].doubleValue;
  return INFINITY;
}

@end

// Enough halvings to place a word within a millisecond in a minute's clip.
static const int TextWordSearchSteps = 16;

static NSInteger TextWordCounted(double (^countAt)(double), double seconds) {
  return (NSInteger)floor(countAt(seconds) + 1e-4);
}

TextWordTimes *TextWordTimesCounted(double (^countAt)(double seconds), double duration, double elapsed, NSUInteger count,
                                    NSUInteger visible) {
  if (!count) return nil;
  NSInteger now = TextWordCounted(countAt, elapsed);
  if (now < 1 && TextWordCounted(countAt, duration) < 1) return nil;
  NSInteger reach = MIN(now, (NSInteger)count + 1);
  NSInteger from = MAX(reach - (NSInteger)visible - 1, 1);
  NSMutableArray<NSNumber *> *seconds = [NSMutableArray array], *words = [NSMutableArray array];
  for (NSInteger word = 1; word < from; ++word) {
    [seconds addObject:@(-1e6)];
    [words addObject:@(word)];
  }
  for (NSInteger word = from; word <= reach; ++word) {
    double low = 0, high = MAX(elapsed, 0);
    if (TextWordCounted(countAt, 0) >= word) high = 0;
    for (int step = 0; step < TextWordSearchSteps && high - low > 1e-4; ++step) {
      double middle = (low + high) / 2;
      if (TextWordCounted(countAt, middle) >= word) high = middle;
      else low = middle;
    }
    [seconds addObject:@(high)];
    [words addObject:@(word)];
  }
  // Before the first word nothing is said or shown yet, which a first word
  // far off says.
  if (!seconds.count) {
    [seconds addObject:@(1e6)];
    [words addObject:@1];
  }
  return [TextWordTimes timesWithSeconds:seconds words:words];
}

CGFloat TextSaidSlideAt(double since) {
  double t = MIN(MAX(since / TextSaidSlide, 0), 1);
  return (CGFloat)(1 - pow(1 - t, 3));
}

CGFloat TextSaidFadeAt(double since) {
  return (CGFloat)MIN(MAX(since / TextSaidFade, 0), 1);
}

CGFloat TextSaidCrossAt(double since) {
  double t = MIN(MAX(since / TextSaidCross, 0), 1);
  return (CGFloat)(t * t * (3 - 2 * t));
}
