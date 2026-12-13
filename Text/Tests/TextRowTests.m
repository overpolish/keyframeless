/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The Text row against a host double: it shows the stored text with its
// accented words set apart, typing writes the text with its accents carried
// through, its menu accents words only when the template has an accent, and
// it fits Said Word's slider to the text's words.
#import "InspectorHost.h"
#import "TextParameters.h"
#import "TextTextRow.h"

@import InspectorControls;

#import <assert.h>
#import <stdio.h>

static ICTextArea *AreaOf(NSView *row) {
  for (NSView *view in row.subviews)
    if ([view isKindOfClass:ICTextArea.class]) return (ICTextArea *)view;
  return nil;
}

static NSString *const AccentLook = @"{\"accent\": {\"font\": \"Helvetica-Bold\", \"scale\": 1.5}}";

// The stored markup shows as plain text, its accented words in a heavier
// face and another colour.
static void testRefreshShowsAccents(void) {
  InspectorHost *host = [InspectorHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextTextRow *row = [[TextTextRow alloc] initWithAPIManager:host clock:clock];
  host.values[@(TextParameterString)] = @"The *quick* fox";
  host.values[@(TextParameterLook)] = AccentLook;
  [row refreshInspectorValuesInAction:host];
  NSTextStorage *shown = AreaOf(row).textView.textStorage;
  assert([shown.string isEqualToString:@"The quick fox"]);
  NSColor *plain = [shown attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:NULL];
  NSColor *accented = [shown attribute:NSForegroundColorAttributeName atIndex:5 effectiveRange:NULL];
  assert(![plain isEqual:accented]);
}

// Typing writes the whole text with its markup, the accent following the
// edit, in one host action and one undo step.
static void testTypingKeepsAccents(void) {
  InspectorHost *host = [InspectorHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextTextRow *row = [[TextTextRow alloc] initWithAPIManager:host clock:clock];
  host.values[@(TextParameterString)] = @"The *quick* fox";
  host.values[@(TextParameterLook)] = AccentLook;
  [row refreshInspectorValuesInAction:host];
  ICTextArea *area = AreaOf(row);
  area.onChange(@"The quick brown fox");
  assert([host.values[@(TextParameterString)] isEqualToString:@"The *quick* brown fox"]);
  assert(host.depthAtWrite == 1 && host.undoDepthAtWrite == 1 && [host.undoName isEqualToString:@"Typing"]);
}

// The menu accents the words a range touches, and takes them back; without
// an accent in the template it offers nothing to apply.
static void testMenuAccentsWords(void) {
  InspectorHost *host = [InspectorHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextTextRow *row = [[TextTextRow alloc] initWithAPIManager:host clock:clock];
  host.values[@(TextParameterString)] = @"one two";
  host.values[@(TextParameterLook)] = AccentLook;
  [row refreshInspectorValuesInAction:host];
  ICTextArea *area = AreaOf(row);
  NSMenu *menu = area.menuProvider(NSMakeRange(4, 3));
  NSMenuItem *accent = menu.itemArray.firstObject;
  assert([accent.title isEqualToString:@"Accent"] && accent.action);
  [NSApp sendAction:accent.action to:accent.target from:accent];
  assert([host.values[@(TextParameterString)] isEqualToString:@"one *two*"] && [host.undoName isEqualToString:@"Accent"]);
  NSMenuItem *remove = area.menuProvider(NSMakeRange(4, 0)).itemArray.firstObject;
  assert([remove.title isEqualToString:@"Remove Accent"]);
  NSMenuItem *clear = area.menuProvider(NSMakeRange(0, 0)).itemArray.lastObject;
  [NSApp sendAction:clear.action to:clear.target from:clear];
  assert([host.values[@(TextParameterString)] isEqualToString:@"one two"]);
  host.values[@(TextParameterLook)] = @"{}";
  [row refreshInspectorValuesInAction:host];
  assert(!area.menuProvider(NSMakeRange(0, 3)).itemArray.firstObject.action);
}

// Said Word's slider reaches one past the last word, refitted only when the
// word count changes, punctuation going with its word as the layout has it.
static void testSaidWordFitsTheWords(void) {
  InspectorHost *host = [InspectorHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextTextRow *row = [[TextTextRow alloc] initWithAPIManager:host clock:clock];
  host.values[@(TextParameterString)] = @"Hello, *big* world!";
  [row refreshInspectorValuesInAction:host];
  assert(host.sliderMaximums[@(TextParameterWord)].intValue == 4 && host.rangeChanges == 1);
  host.values[@(TextParameterString)] = @"Hello, small world!";
  [row refreshInspectorValuesInAction:host];
  assert(host.rangeChanges == 1);
  host.values[@(TextParameterString)] = @"Hello";
  [row refreshInspectorValuesInAction:host];
  assert(host.sliderMaximums[@(TextParameterWord)].intValue == 2 && host.rangeChanges == 2);
}

// Said Word is dimmed while the clip ignores which word is said, and comes
// back with Word by Word on, or with a template that marks the said word.
static void testSaidWordDimsWhenIgnored(void) {
  InspectorHost *host = [InspectorHost new];
  TextTextRow *row = [[TextTextRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  host.values[@(TextParameterString)] = @"Hello world";
  host.values[@(TextParameterLook)] = @"{}";
  host.values[@(TextParameterWordByWord)] = @NO;
  [row refreshInspectorValuesInAction:host];
  assert(host.flags[@(TextParameterWord)].intValue == kFxParameterFlag_DISABLED);
  host.values[@(TextParameterWordByWord)] = @YES;
  [row refreshInspectorValuesInAction:host];
  assert(host.flags[@(TextParameterWord)].intValue == kFxParameterFlag_DEFAULT);
  host.values[@(TextParameterWordByWord)] = @NO;
  host.values[@(TextParameterLook)] = @"{\"words\": {\"coloured\": true, \"color\": \"#ffcc00\"}}";
  [row refreshInspectorValuesInAction:host];
  assert(host.flags[@(TextParameterWord)].intValue == kFxParameterFlag_DEFAULT);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testRefreshShowsAccents();
    testTypingKeepsAccents();
    testMenuAccentsWords();
    testSaidWordFitsTheWords();
    testSaidWordDimsWhenIgnored();
  }
  puts("TextRowTests passed");
  return 0;
}
