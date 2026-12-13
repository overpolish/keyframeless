/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// When each word is said. Until Steno supplies word timings, the words are
// said one after another at an even pace over the first `span` seconds of
// the clip: word `index` of `count` at `index * span / count`.
double TextWordSaidAt(NSUInteger index, NSUInteger count, double span);

// The word being said `elapsed` seconds into the clip and how long ago it
// was said. The last word stays said to the end. With no span to say them in,
// as in a still preview, the first word, said long ago. NSNotFound with no
// words.
typedef struct {
  NSUInteger word;
  double since;
} TextSaid;
TextSaid TextSaidAt(double elapsed, NSUInteger count, double span);

// When each word is said, from data such as a transcript's timings: marks
// at times in seconds into the clip, each the number of the word that starts
// there, from 1, or 0 for nothing being said. A word repeated in a run of
// marks keeps saying from the first of them. Marks naming a word the text
// does not have say nothing.
@interface TextWordTimes : NSObject
// Sorted by time; nil with no marks.
+ (nullable instancetype)timesWithSeconds:(NSArray<NSNumber *> *)seconds words:(NSArray<NSNumber *> *)words;
@property(nonatomic, readonly, copy) NSArray<NSNumber *> *seconds, *words;
// The word being said `elapsed` seconds in, for a text of `count` words, and
// how long ago it started; NSNotFound before the first mark and while a mark
// says nothing.
- (TextSaid)saidAt:(double)elapsed count:(NSUInteger)count;
// When word `index` (from 0) is first said, INFINITY when it never is.
- (double)startOfWord:(NSUInteger)index;
@end

// Word timings from a value that counts the words said, read through
// `countAt` at seconds into a clip `duration` long: below 1 before the first
// word, each word's number from 1 as it starts, and past the last word once
// the marks clear. Rounding it down gives the word being said whatever the
// interpolation between its keyframes, and since it only rises, when a word
// started is found by halving the stretch before `elapsed`. Only the words
// whose start still shows are searched: the one being said, the one before
// it, and the `visible` before those that a visible-words window needs;
// earlier words were said long before. Nil when the count stays below 1 now
// and at the clip's end, as it does with no keyframes, for words paced
// evenly.
TextWordTimes *_Nullable TextWordTimesCounted(double (^countAt)(double seconds), double duration, double elapsed,
                                              NSUInteger count, NSUInteger visible);

// How far a mark has moved from the word before to the said word `since`
// seconds after it was said, from 0 to 1: eased out over `TextSaidSlide`, as
// Screenwide's underline moves but at half its pace, which read as a jump.
CGFloat TextSaidSlideAt(double since);
static const double TextSaidSlide = 0.3;

// How far the said word's glow has come up, from 0 to 1, rising evenly over
// `TextSaidFade` while the word before's dies away.
CGFloat TextSaidFadeAt(double since);
static const double TextSaidFade = 0.3;

// How far a mark has crossed over to a said word on another line `since`
// seconds after it was said, from 0 to 1: it fades in there while it fades out
// on the word before, eased in and out over `TextSaidCross`, as long as a
// slide along a line takes, so it never pops from line to line.
CGFloat TextSaidCrossAt(double since);
static const double TextSaidCross = 0.3;

NS_ASSUME_NONNULL_END
