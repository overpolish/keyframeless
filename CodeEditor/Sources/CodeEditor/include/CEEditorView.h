/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

#import "CECompletion.h"
#import "CEGrammar.h"

NS_ASSUME_NONNULL_BEGIN

// A GLSL code editor: monospaced text that scrolls rather than wraps, with
// line numbers, syntax colouring (CEGrammar.h), a list completing the word at
// the caret, and a bar under the text for the host's error, its line marked
// in the text and the gutter. Nothing typed is auto-corrected. Edits are
// reported once typing pauses.
@interface CEEditorView : NSView
// The text; setting it reports nothing and clears the undo history.
@property(nonatomic, copy) NSString *text;
// Called 0.4 seconds after the last edit with the whole text.
@property(nonatomic, copy, nullable) void (^onChange)(NSString *text);
// Names the host provides to the code, coloured like the source's own
// uniforms.
@property(nonatomic, copy) NSSet<NSString *> *names;
// The directive kinds the host reads, which colour green; nil colours any.
@property(nonatomic, copy, nullable) NSSet<NSString *> *directiveKinds;
// What the text is written in, which sets its colouring; GLSL by default.
@property(nonatomic) CELanguage language;
// What the completion list offers, matched against the word being typed.
// The list shows once a word is started, or with Control-Space or Escape for
// everything that fits at the caret.
@property(nonatomic, copy) NSArray<CECompletion *> *completions;
// What fits where the word at the caret starts, given the whole text, for
// text whose words depend on their place, as JSON values depend on their key;
// nil falls back to `completions`. What it gives shows even before a word is
// started, so an empty value lists its choices.
@property(nonatomic, copy, nullable) NSArray<CECompletion *> *_Nullable (^completionsAtCaret)(NSString *text, NSUInteger wordStart);
// Shows `message` in the error bar, naming `line` (from 1, 0 for none) and
// marking it, or hides the bar for nil.
- (void)showError:(nullable NSString *)message line:(NSInteger)line;
@property(nonatomic, readonly, copy, nullable) NSString *errorMessage;
@property(nonatomic, readonly) NSInteger errorLine;
// Section tabs along the top, one title a section; none hides the strip. The
// host keeps each section's text and sets it when its tab is picked.
@property(nonatomic, copy) NSArray<NSString *> *tabTitles;
@property(nonatomic) NSUInteger selectedTab;
// A tab was picked. An edit still waiting for typing to pause is reported
// first, so it lands in the section it was made in.
@property(nonatomic, copy, nullable) void (^onSelectTab)(NSUInteger index);
// Picks tab `index` as a click would.
- (void)selectTab:(NSUInteger)index;
// Buttons at the tab strip's right, one a title in `exportTitles`, each
// copying what `exportText` returns for its index to the pasteboard and
// reading "Copied" for a moment.
@property(nonatomic, copy) NSArray<NSString *> *exportTitles;
@property(nonatomic, copy, nullable) NSString *_Nullable (^exportText)(NSUInteger index);
@property(nonatomic, readonly, copy) NSArray<NSButton *> *exportButtons;
// A button after them, titled `importTitle`, handing `onImport` the
// pasteboard's text, nil when it holds none; with no title there is none.
@property(nonatomic, copy, nullable) NSString *importTitle;
@property(nonatomic, copy, nullable) void (^onImport)(NSString *_Nullable text);
@property(nonatomic, readonly) NSButton *importButton;
// Gets the first refusal on a paste: return YES to take the text instead of
// it being inserted, as a host taking a whole document in a format of its own.
@property(nonatomic, copy, nullable) BOOL (^onPaste)(NSString *text);
// Where copies go and pastes come from: the general pasteboard unless set.
@property(nonatomic) NSPasteboard *pasteboard;
// The text view, for focusing and tests.
@property(nonatomic, readonly) NSTextView *textView;
// The completions showing for the word at the caret, empty when the list is
// hidden.
@property(nonatomic, readonly, copy) NSArray<CECompletion *> *shownCompletions;
@end

NS_ASSUME_NONNULL_END
