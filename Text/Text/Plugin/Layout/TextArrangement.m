/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextArrangement.h"

static BOOL TextInRuns(NSRange word, NSArray<NSValue *> *runs) {
  for (NSValue *run in runs)
    if (NSLocationInRange(word.location, run.rangeValue)) return YES;
  return NO;
}

NSString *TextStackedText(NSString *text, NSArray<NSValue *> *accentRanges) {
  NSMutableString *stacked = [text mutableCopy];
  NSCharacterSet *breaks = NSCharacterSet.newlineCharacterSet, *spaces = NSCharacterSet.whitespaceCharacterSet;
  __block NSUInteger onLine = 0;
  __block BOOL previousAccented = NO;
  __block NSUInteger previousEnd = 0;
  [text enumerateSubstringsInRange:NSMakeRange(0, text.length)
                           options:NSStringEnumerationByWords | NSStringEnumerationSubstringNotRequired
                        usingBlock:^(NSString *__unused word, NSRange range, NSRange __unused enclosing,
                                     BOOL *__unused stop) {
                          BOOL accented = TextInRuns(range, accentRanges);
                          NSRange gap = NSMakeRange(previousEnd, range.location - previousEnd);
                          BOOL broken = [[text substringWithRange:gap] rangeOfCharacterFromSet:breaks].location != NSNotFound;
                          if (broken || previousEnd == 0) onLine = 0;
                          // A new line where an accented run starts or ends,
                          // or where plain words fill one.
                          BOOL wanted = onLine > 0 && (accented != previousAccented ||
                                                       (!accented && onLine >= TextStackWordsPerLine));
                          NSUInteger space = range.location;
                          while (wanted && space > previousEnd) {
                            if ([spaces characterIsMember:[text characterAtIndex:space - 1]]) {
                              [stacked replaceCharactersInRange:NSMakeRange(space - 1, 1) withString:@"\n"];
                              onLine = 0;
                              break;
                            }
                            --space;
                          }
                          ++onLine;
                          previousAccented = accented;
                          previousEnd = NSMaxRange(range);
                        }];
  return stacked;
}
