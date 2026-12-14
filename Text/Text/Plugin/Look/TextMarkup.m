/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMarkup.h"

// The words of `text`, in order.
static NSArray<NSValue *> *TextWordsOf(NSString *text) {
  NSMutableArray<NSValue *> *words = [NSMutableArray array];
  [text enumerateSubstringsInRange:NSMakeRange(0, text.length)
                           options:NSStringEnumerationByWords | NSStringEnumerationSubstringNotRequired
                        usingBlock:^(NSString *__unused word, NSRange range, NSRange __unused enclosing,
                                     BOOL *__unused stop) {
                          [words addObject:[NSValue valueWithRange:range]];
                        }];
  return words;
}

static BOOL TextRangesTouch(NSRange word, NSRange span) {
  return span.length && word.location < NSMaxRange(span) && span.location < NSMaxRange(word);
}

// The words of `text` that any of `spans` reaches into.
static NSArray<NSValue *> *TextWordsReached(NSString *text, NSArray<NSValue *> *spans) {
  NSMutableArray<NSValue *> *reached = [NSMutableArray array];
  for (NSValue *word in TextWordsOf(text))
    for (NSValue *span in spans)
      if (TextRangesTouch(word.rangeValue, span.rangeValue)) {
        [reached addObject:word];
        break;
      }
  return reached;
}

@implementation TextMarkup {
  // The accented words, one range each, in order.
  NSArray<NSValue *> *_words;
}

- (NSUInteger)wordCount {
  return TextWordsOf(self.plainText).count;
}

- (NSArray<NSString *> *)words {
  NSMutableArray<NSString *> *words = [NSMutableArray array];
  for (NSValue *word in TextWordsOf(self.plainText)) [words addObject:[self.plainText substringWithRange:word.rangeValue]];
  return words;
}

// Read in one pass as characters and markers, so escapes never need looking
// back for: unescaped asterisks pair up in order, and one left over is
// literal.
+ (instancetype)markupWithString:(NSString *)string {
  NSMutableString *plain = [NSMutableString string];
  NSMutableArray<NSNumber *> *stars = [NSMutableArray array];
  for (NSUInteger i = 0; i < string.length; ++i) {
    unichar c = [string characterAtIndex:i];
    if (c == '\\' && i + 1 < string.length) {
      [plain appendFormat:@"%C", [string characterAtIndex:++i]];
    } else if (c == '*') {
      [stars addObject:@(plain.length)];
    } else {
      [plain appendFormat:@"%C", c];
    }
  }
  if (stars.count % 2) {
    // The unclosed asterisk goes back in as the character it was.
    [plain insertString:@"*" atIndex:stars.lastObject.unsignedIntegerValue];
    [stars removeLastObject];
  }
  NSMutableArray<NSValue *> *spans = [NSMutableArray array];
  for (NSUInteger i = 0; i + 1 < stars.count; i += 2) {
    NSUInteger start = stars[i].unsignedIntegerValue, end = stars[i + 1].unsignedIntegerValue;
    [spans addObject:[NSValue valueWithRange:NSMakeRange(start, end - start)]];
  }
  return [[self alloc] initWithPlainText:plain accentRanges:spans];
}

- (instancetype)initWithPlainText:(NSString *)plainText accentRanges:(NSArray<NSValue *> *)accentRanges {
  if ((self = [super init])) {
    _plainText = [plainText copy];
    _words = TextWordsReached(_plainText, accentRanges);
  }
  return self;
}

// Neighbouring accented words, with only white space between them, make one
// run.
- (NSArray<NSValue *> *)accentRanges {
  NSMutableArray<NSValue *> *runs = [NSMutableArray array];
  NSCharacterSet *space = NSCharacterSet.whitespaceAndNewlineCharacterSet;
  for (NSValue *word in _words) {
    NSRange range = word.rangeValue, last = runs.lastObject.rangeValue;
    NSString *between = runs.count && range.location >= NSMaxRange(last)
                            ? [_plainText substringWithRange:NSMakeRange(NSMaxRange(last), range.location - NSMaxRange(last))]
                            : nil;
    if (between && [between stringByTrimmingCharactersInSet:space].length == 0)
      runs[runs.count - 1] = [NSValue valueWithRange:NSUnionRange(last, range)];
    else
      [runs addObject:word];
  }
  return runs;
}

static void TextAppendEscaped(NSMutableString *out, NSString *text) {
  for (NSUInteger i = 0; i < text.length; ++i) {
    unichar c = [text characterAtIndex:i];
    if (c == '*' || c == '\\') [out appendString:@"\\"];
    [out appendFormat:@"%C", c];
  }
}

- (NSString *)string {
  NSMutableString *out = [NSMutableString string];
  NSUInteger at = 0;
  for (NSValue *run in self.accentRanges) {
    NSRange range = run.rangeValue;
    TextAppendEscaped(out, [_plainText substringWithRange:NSMakeRange(at, range.location - at)]);
    [out appendString:@"*"];
    TextAppendEscaped(out, [_plainText substringWithRange:range]);
    [out appendString:@"*"];
    at = NSMaxRange(range);
  }
  TextAppendEscaped(out, [_plainText substringFromIndex:at]);
  return out;
}

- (BOOL)isAccentedAtIndex:(NSUInteger)index {
  for (NSValue *word in _words)
    if (NSLocationInRange(index, word.rangeValue)) return YES;
  return NO;
}

- (TextMarkup *)markupFollowingEditTo:(NSString *)plainText {
  NSString *before = _plainText;
  NSUInteger prefix = 0, suffix = 0, shorter = MIN(before.length, plainText.length);
  while (prefix < shorter && [before characterAtIndex:prefix] == [plainText characterAtIndex:prefix]) ++prefix;
  while (suffix < shorter - prefix &&
         [before characterAtIndex:before.length - 1 - suffix] == [plainText characterAtIndex:plainText.length - 1 - suffix])
    ++suffix;
  NSUInteger changedEnd = before.length - suffix, insertedEnd = plainText.length - suffix;
  NSInteger shift = (NSInteger)plainText.length - (NSInteger)before.length;
  NSMutableArray<NSValue *> *spans = [NSMutableArray array];
  for (NSValue *word in _words) {
    NSRange range = word.rangeValue;
    if (NSMaxRange(range) <= prefix) {
      [spans addObject:word];
    } else if (range.location >= changedEnd) {
      [spans addObject:[NSValue valueWithRange:NSMakeRange((NSUInteger)((NSInteger)range.location + shift), range.length)]];
    } else if (range.location < prefix || NSMaxRange(range) > changedEnd) {
      // Part of the word survives, so it reaches over what replaced the rest.
      NSUInteger start = MIN(range.location, prefix);
      NSUInteger end = NSMaxRange(range) > changedEnd ? (NSUInteger)((NSInteger)NSMaxRange(range) + shift) : insertedEnd;
      [spans addObject:[NSValue valueWithRange:NSMakeRange(start, MAX(end, start) - start)]];
    }
  }
  return [[TextMarkup alloc] initWithPlainText:plainText accentRanges:spans];
}

// The words `range` touches: the word at or just before it when it is empty.
- (NSArray<NSValue *> *)wordsTouchedBy:(NSRange)range {
  NSRange reach = range.length ? range : NSMakeRange(range.location, 1);
  NSArray<NSValue *> *touched = TextWordsReached(_plainText, @[ [NSValue valueWithRange:reach] ]);
  if (!touched.count && range.location > 0)
    touched = TextWordsReached(_plainText, @[ [NSValue valueWithRange:NSMakeRange(range.location - 1, 1)] ]);
  return touched;
}

- (BOOL)isAccentedThroughRange:(NSRange)range {
  NSArray<NSValue *> *touched = [self wordsTouchedBy:range];
  for (NSValue *word in touched)
    if (![_words containsObject:word]) return NO;
  return touched.count > 0;
}

- (TextMarkup *)markupTogglingAccentInRange:(NSRange)range {
  NSArray<NSValue *> *touched = [self wordsTouchedBy:range];
  NSMutableArray<NSValue *> *words = [_words mutableCopy];
  if ([self isAccentedThroughRange:range])
    [words removeObjectsInArray:touched];
  else
    for (NSValue *word in touched)
      if (![words containsObject:word]) [words addObject:word];
  return [[TextMarkup alloc] initWithPlainText:_plainText accentRanges:words];
}

- (TextMarkup *)markupWithoutAccents {
  return [[TextMarkup alloc] initWithPlainText:_plainText accentRanges:@[]];
}

@end
