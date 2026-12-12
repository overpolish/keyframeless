/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Accent markup in the Text parameter: reading it with its escapes, writing
// it back, carrying a choice of words through edits, and toggling words.
#import <Foundation/Foundation.h>
#import <assert.h>
#import <stdio.h>

#import "TextArrangement.h"
#import "TextMarkup.h"

static NSArray<NSString *> *Accented(TextMarkup *markup) {
  NSMutableArray<NSString *> *words = [NSMutableArray array];
  for (NSValue *range in markup.accentRanges) [words addObject:[markup.plainText substringWithRange:range.rangeValue]];
  return words;
}

// Asterisks pair up around accented words, escapes keep a character literal,
// an unclosed asterisk stays as text, and a span reaching into part of a word
// takes the whole word.
static void testReadingMarkup(void) {
  TextMarkup *markup = [TextMarkup markupWithString:@"The *quick* fox"];
  assert([markup.plainText isEqualToString:@"The quick fox"] && [Accented(markup) isEqualToArray:@[ @"quick" ]]);
  TextMarkup *escaped = [TextMarkup markupWithString:@"5 \\* 3 \\\\ *done*"];
  assert([escaped.plainText isEqualToString:@"5 * 3 \\ done"] && [Accented(escaped) isEqualToArray:@[ @"done" ]]);
  TextMarkup *unclosed = [TextMarkup markupWithString:@"a *b* c *d"];
  assert([unclosed.plainText isEqualToString:@"a b c *d"] && [Accented(unclosed) isEqualToArray:@[ @"b" ]]);
  TextMarkup *partial = [TextMarkup markupWithString:@"jum*pi*ng frogs"];
  assert([Accented(partial) isEqualToArray:@[ @"jumping" ]]);
  assert(![TextMarkup markupWithString:@"no accents"].accentRanges.count);
  assert(![TextMarkup markupWithString:@"empty ** here"].accentRanges.count);
}

// Writing gives back markup that reads the same; neighbouring accented words
// join one run, and literal asterisks and backslashes are escaped.
static void testWritingMarkup(void) {
  NSString *source = @"Say *hello* to 2\\*3 and \\\\ *big bold* words";
  TextMarkup *markup = [TextMarkup markupWithString:source];
  TextMarkup *again = [TextMarkup markupWithString:markup.string];
  assert([again.plainText isEqualToString:markup.plainText] && [again.accentRanges isEqualToArray:markup.accentRanges]);
  TextMarkup *apart = [TextMarkup markupWithString:@"*one* *two* three"];
  assert([apart.string isEqualToString:@"*one two* three"]);
  assert([[[TextMarkup alloc] initWithPlainText:@"a*b" accentRanges:@[]].string isEqualToString:@"a\\*b"]);
}

// Edits carry the choice along: words before and after the change keep it,
// typing onto an accented word grows it, a word typed after a space does not
// join, a word removed whole is gone, and a word partly replaced keeps it.
static void testFollowingEdits(void) {
  TextMarkup *markup = [TextMarkup markupWithString:@"The *quick* brown fox"];
  assert([Accented([markup markupFollowingEditTo:@"So the quick brown fox"]) isEqualToArray:@[ @"quick" ]]);
  assert([Accented([markup markupFollowingEditTo:@"The quickest brown fox"]) isEqualToArray:@[ @"quickest" ]]);
  assert([Accented([markup markupFollowingEditTo:@"The quick red brown fox"]) isEqualToArray:@[ @"quick" ]]);
  assert(![markup markupFollowingEditTo:@"The brown fox"].accentRanges.count);
  assert([Accented([markup markupFollowingEditTo:@"The quaint brown fox"]) isEqualToArray:@[ @"quaint" ]]);
  assert([Accented([markup markupFollowingEditTo:@"The quick brown fox jumps"]) isEqualToArray:@[ @"quick" ]]);
  TextMarkup *last = [TextMarkup markupWithString:@"over the *dog*"];
  assert([Accented([last markupFollowingEditTo:@"over a dog"]) isEqualToArray:@[ @"dog" ]]);
}

// Toggling accents the words a range touches, or makes them plain when all
// of them already are; a caret toggles the word it sits in or ends.
static void testTogglingWords(void) {
  TextMarkup *markup = [TextMarkup markupWithString:@"one two three"];
  TextMarkup *two = [markup markupTogglingAccentInRange:NSMakeRange(5, 0)];
  assert([Accented(two) isEqualToArray:@[ @"two" ]] && [two isAccentedThroughRange:NSMakeRange(4, 3)]);
  TextMarkup *span = [two markupTogglingAccentInRange:NSMakeRange(2, 6)];
  assert([Accented(span) isEqualToArray:@[ @"one two" ]]);
  assert([Accented([span markupTogglingAccentInRange:NSMakeRange(0, 7)]) count] == 0);
  assert([Accented([markup markupTogglingAccentInRange:NSMakeRange(13, 0)]) isEqualToArray:@[ @"three" ]]);
  assert(![span markupWithoutAccents].accentRanges.count && ![two isAccentedThroughRange:NSMakeRange(0, 7)]);
}

// A stack puts each accented run on a line of its own and the other words two
// to a line, every character keeping its place.
static void testStacking(void) {
  NSString *text = @"one two three big four five";
  NSRange big = [text rangeOfString:@"big"];
  NSString *stacked = TextStackedText(text, @[ [NSValue valueWithRange:big] ]);
  assert(stacked.length == text.length);
  assert([stacked isEqualToString:@"one two\nthree\nbig\nfour five"]);
  assert([TextStackedText(@"a b c d e", @[]) isEqualToString:@"a b\nc d\ne"]);
  assert([TextStackedText(@"a\nb c d", @[]) isEqualToString:@"a\nb c\nd"]);
}

int main(void) {
  @autoreleasepool {
    testReadingMarkup();
    testWritingMarkup();
    testFollowingEdits();
    testTogglingWords();
    testStacking();
  }
  puts("MarkupTests passed");
  return 0;
}
