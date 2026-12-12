/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// How many plain words a stack sets to a line.
static const NSUInteger TextStackWordsPerLine = 2;

// `text` stacked: each run of `accentRanges` on a line of its own, and the
// other words TextStackWordsPerLine to a line, by turning the space before a
// line's first word into a line break. Breaks the text already has stand,
// and every character keeps its place.
NSString *TextStackedText(NSString *text, NSArray<NSValue *> *accentRanges);

NS_ASSUME_NONNULL_END
