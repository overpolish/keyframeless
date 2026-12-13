/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The editor as someone typing meets it: colours that tell code apart, a
// completion list that follows the word and inserts the pick, indentation
// that keeps its place, edits reported once typing pauses, and the host's
// error on its line, and copying for and pasting from the host.
#import <assert.h>

#import "CodeEditor.h"
#import "CETextView.h"

static CEEditorView *Editor(void) {
  NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 600, 400)
                                                 styleMask:NSWindowStyleMaskTitled
                                                   backing:NSBackingStoreBuffered
                                                     defer:YES];
  CEEditorView *editor = [[CEEditorView alloc] initWithFrame:NSMakeRect(0, 0, 600, 400)];
  [window.contentView addSubview:editor];
  [window makeFirstResponder:editor.textView];
  return editor;
}

static NSColor *ColourAt(CEEditorView *editor, NSString *word) {
  NSRange range = [editor.text rangeOfString:word];
  assert(range.location != NSNotFound);
  return [editor.textView.textStorage attribute:NSForegroundColorAttributeName atIndex:range.location effectiveRange:NULL];
}

static void Settle(NSTimeInterval seconds) {
  [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}

static void Type(CEEditorView *editor, NSString *text) {
  [editor.textView insertText:text replacementRange:editor.textView.selectedRange];
}

static void KeyWith(CEEditorView *editor, unsigned short code, NSEventModifierFlags modifiers) {
  NSEvent *event = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:modifiers timestamp:0
                                windowNumber:0 context:nil characters:@"" charactersIgnoringModifiers:@"" isARepeat:NO keyCode:code];
  [editor.textView keyDown:event];
}

static void Key(CEEditorView *editor, unsigned short code) {
  KeyWith(editor, code, 0);
}

// Completions start with the typed word in any case, never repeat it
// exactly, and stop at the limit.
static void testCompletionsMatchTheWord(void) {
  NSArray *all = @[
    [[CECompletion alloc] initWithName:@"iTime" detail:@"" insert:@"iTime"],
    [[CECompletion alloc] initWithName:@"iText" detail:@"" insert:@"iText"],
    [[CECompletion alloc] initWithName:@"mix" detail:@"" insert:@"mix("]
  ];
  NSArray<CECompletion *> *matches = CECompletionsMatching(all, @"IT", 8);
  assert(matches.count == 2 && [matches[0].name isEqualToString:@"iTime"]);
  assert(CECompletionsMatching(all, @"iTime", 8).count == 0 && CECompletionsMatching(all, @"i", 1).count == 1);
  assert(CECompletionsMatching(all, @"", 8).count == 3);
}

// Keywords, the host's names, the source's own uniforms, function calls and
// known directives each take their colour; an unknown directive stays a
// comment.
static void testColoursTellCodeApart(void) {
  CEEditorView *editor = Editor();
  editor.names = [NSSet setWithObject:@"iTime"];
  editor.directiveKinds = [NSSet setWithObject:@"#float"];
  editor.text = @"// #float label=\"Amount\" max=2\nuniform float uAmount;\n// #nope\nvoid f() { mix(iTime, uAmount, 0.5); }\n";
  Settle(0.05);
  assert([ColourAt(editor, @"void") isEqual:CEKeyword()] && [ColourAt(editor, @"iTime") isEqual:CEName()]);
  assert([ColourAt(editor, @"uAmount;") isEqual:CEName()] && [ColourAt(editor, @"mix") isEqual:CEFunction()]);
  assert([ColourAt(editor, @"#float") isEqual:CEDirective()] && [ColourAt(editor, @"#nope") isEqual:CEComment()]);
  assert([ColourAt(editor, @"\"Amount\"") isEqual:CEString()] && [ColourAt(editor, @"2\n") isEqual:CENumber()]);
}

// JSON colours its keys, strings, numbers and literals, and none of GLSL's
// words.
static void testJSONColoursItsParts(void) {
  CEEditorView *editor = Editor();
  editor.language = CELanguageJSON;
  editor.text = @"{\"shape\": \"sine\", \"amplitude\": -2.5, \"on\": true, \"float\": null}\n";
  Settle(0.05);
  assert([ColourAt(editor, @"\"shape\"") isEqual:CEName()] && [ColourAt(editor, @"\"sine\"") isEqual:CEString()]);
  assert([ColourAt(editor, @"-2.5") isEqual:CENumber()] && [ColourAt(editor, @"true") isEqual:CEKeyword()]);
  assert([ColourAt(editor, @"\"float\"") isEqual:CEName()] && [ColourAt(editor, @"null") isEqual:CEKeyword()]);
}

// Typing shows the completions for the word; the arrows move through them,
// Return inserts the pick in place of the word, and Escape hides the list.
static void testCompletingTheWord(void) {
  CEEditorView *editor = Editor();
  editor.completions = @[
    [[CECompletion alloc] initWithName:@"textMasks" detail:@"(p)" insert:@"textMasks("],
    [[CECompletion alloc] initWithName:@"textDistance" detail:@"(p)" insert:@"textDistance("]
  ];
  Type(editor, @"float d = tex");
  assert(editor.shownCompletions.count == 2);
  Key(editor, 125);
  Key(editor, 36);
  assert([editor.text isEqualToString:@"float d = textDistance("] && !editor.shownCompletions.count);
  Type(editor, @" text");
  assert(editor.shownCompletions.count == 2);
  Key(editor, 53);
  assert(!editor.shownCompletions.count && [editor.text hasSuffix:@" text"]);
}

// With no word started the list stays hidden until asked for: Control-Space
// or Escape shows everything, and Escape hides it again.
static void testCompletionsOnRequest(void) {
  CEEditorView *editor = Editor();
  editor.completions = @[
    [[CECompletion alloc] initWithName:@"mix" detail:@"" insert:@"mix("],
    [[CECompletion alloc] initWithName:@"max" detail:@"" insert:@"max("]
  ];
  Type(editor, @"float a = ");
  assert(!editor.shownCompletions.count);
  KeyWith(editor, 49, NSEventModifierFlagControl);
  assert(editor.shownCompletions.count == 2);
  Key(editor, 53);
  assert(!editor.shownCompletions.count);
  Key(editor, 53);
  assert(editor.shownCompletions.count == 2 && [editor.text isEqualToString:@"float a = "]);
}

// Completions the host fits to the caret's place show as soon as the caret
// is there, an empty JSON value listing its choices; a JSON word takes its
// hyphens, so `ease-` narrows the list and the pick replaces all of it.
static void testCompletionsFitTheirPlace(void) {
  CEEditorView *editor = Editor();
  editor.language = CELanguageJSON;
  NSArray *easings = @[ @"linear", @"ease-in", @"ease-out", @"ease-in-out", @"back-out" ];
  editor.completionsAtCaret = ^NSArray<CECompletion *> *(NSString *text, NSUInteger start) {
    if (![[text substringToIndex:start] hasSuffix:@"\"easing\": \""]) return nil;
    NSMutableArray *choices = [NSMutableArray array];
    for (NSString *name in easings) [choices addObject:[[CECompletion alloc] initWithName:name detail:@"" insert:name]];
    return choices;
  };
  Type(editor, @"{\"easing\": \"");
  assert(editor.shownCompletions.count == 5);
  Type(editor, @"ease-");
  assert(editor.shownCompletions.count == 3 && [editor.shownCompletions[1].name isEqualToString:@"ease-out"]);
  Key(editor, 125);
  Key(editor, 36);
  assert([editor.text isEqualToString:@"{\"easing\": \"ease-out"] && !editor.shownCompletions.count);
  Type(editor, @"\", \"x\": ");
  assert(!editor.shownCompletions.count);
}

// Tab indents by two spaces and a new line keeps the indent of the one it
// breaks.
static void testIndentKeepsItsPlace(void) {
  CEEditorView *editor = Editor();
  [editor.textView insertTab:nil];
  Type(editor, @"a;");
  [editor.textView insertNewline:nil];
  Type(editor, @"b;");
  assert([editor.text isEqualToString:@"  a;\n  b;"]);
}

// Edits are reported once typing pauses, setting the text reports nothing,
// and the host's error marks its line until it clears.
static void testEditsAndErrors(void) {
  CEEditorView *editor = Editor();
  __block NSUInteger reports = 0;
  __block NSString *reported = nil;
  editor.onChange = ^(NSString *text) {
    ++reports;
    reported = text;
  };
  editor.text = @"one\ntwo\n";
  Settle(0.6);
  assert(reports == 0);
  Type(editor, @"x");
  Type(editor, @"y");
  Settle(0.1);
  assert(reports == 0);
  Settle(0.6);
  assert(reports == 1 && [reported hasPrefix:@"xy"]);
  [editor showError:@"'two' : undeclared identifier" line:2];
  NSUInteger two = [editor.text rangeOfString:@"two"].location;
  assert(editor.errorLine == 2 &&
         [editor.textView.textStorage attribute:NSBackgroundColorAttributeName atIndex:two effectiveRange:NULL]);
  [editor showError:nil line:2];
  assert(editor.errorLine == 0 && !editor.errorMessage &&
         ![editor.textView.textStorage attribute:NSBackgroundColorAttributeName atIndex:two effectiveRange:NULL]);
}

// Tabs show for sections and hide without them; picking one reports a
// waiting edit first, then the tab.
static void testTabsPickSections(void) {
  CEEditorView *editor = Editor();
  assert(!editor.tabTitles.count);
  editor.tabTitles = @[ @"Face", @"Outline" ];
  NSMutableArray<NSString *> *events = [NSMutableArray array];
  editor.onChange = ^(NSString *text) {
    [events addObject:[@"change " stringByAppendingString:text]];
  };
  editor.onSelectTab = ^(NSUInteger index) {
    [events addObject:[NSString stringWithFormat:@"tab %lu", (unsigned long)index]];
  };
  Type(editor, @"face");
  [editor selectTab:1];
  assert([events isEqualToArray:(@[ @"change face", @"tab 1" ])] && editor.selectedTab == 1);
  Settle(0.6);
  assert(events.count == 2);
  [editor selectTab:5];
  assert(editor.selectedTab == 1);
}

static NSEvent *Command(NSString *key) {
  return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:NSEventModifierFlagCommand timestamp:0
                      windowNumber:0 context:nil characters:key charactersIgnoringModifiers:key isARepeat:NO keyCode:0];
}

// The copy buttons put the host's text on the pasteboard and the import
// button hands it back; a paste goes to the host first, which can take it whole, and is typed in when it does not; and
// Command-V and Command-C work as key equivalents.
static void testCopyAndPaste(void) {
  CEEditorView *editor = Editor();
  NSPasteboard *pasteboard = [NSPasteboard pasteboardWithUniqueName];
  editor.pasteboard = pasteboard;
  assert(!editor.exportButtons.count);
  editor.exportTitles = @[ @"Copy Schema", @"Copy Code" ];
  editor.exportText = ^NSString *(NSUInteger index) { return index ? @"the code" : @"the schema"; };
  NSArray<NSButton *> *buttons = editor.exportButtons;
  assert(buttons.count == 2 && NSMaxX(buttons[0].frame) <= NSMinX(buttons[1].frame));
  [buttons[1] performClick:nil];
  assert([[pasteboard stringForType:NSPasteboardTypeString] isEqualToString:@"the code"]);
  [buttons[0] performClick:nil];
  assert([[pasteboard stringForType:NSPasteboardTypeString] isEqualToString:@"the schema"]);
  // The import button hands over what the pasteboard holds, after the exports.
  assert(editor.importButton.hidden);
  __block NSString *imported = nil;
  editor.importTitle = @"Paste Style";
  editor.onImport = ^(NSString *text) { imported = text; };
  assert(!editor.importButton.hidden && NSMinX(editor.importButton.frame) >= NSMaxX(buttons[1].frame));
  [editor.importButton performClick:nil];
  assert([imported isEqualToString:@"the schema"]);
  __block NSString *offered = nil;
  editor.onPaste = ^BOOL(NSString *text) {
    offered = text;
    return [text hasPrefix:@"// #whole"];
  };
  editor.text = @"";
  [pasteboard clearContents];
  [pasteboard setString:@"// #whole document" forType:NSPasteboardTypeString];
  [editor.textView paste:nil];
  assert([offered isEqualToString:@"// #whole document"] && editor.text.length == 0);
  [pasteboard clearContents];
  [pasteboard setString:@"float x;" forType:NSPasteboardTypeString];
  assert([editor.textView performKeyEquivalent:Command(@"v")]);
  assert([editor.text isEqualToString:@"float x;"]);
  [editor.textView setSelectedRange:NSMakeRange(0, 5)];
  assert([editor.textView performKeyEquivalent:Command(@"c")]);
  assert([[pasteboard stringForType:NSPasteboardTypeString] isEqualToString:@"float"]);
  [pasteboard releaseGlobally];
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testCompletionsMatchTheWord();
    testColoursTellCodeApart();
    testJSONColoursItsParts();
    testCompletingTheWord();
    testCompletionsOnRequest();
    testCompletionsFitTheirPlace();
    testIndentKeepsItsPlace();
    testEditsAndErrors();
    testTabsPickSections();
    testCopyAndPaste();
    puts("CodeEditorTests passed");
  }
  return 0;
}
