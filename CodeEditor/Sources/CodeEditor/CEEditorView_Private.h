/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "CEEditorView.h"

#import "CECompletionListView.h"
#import "CEGrammar.h"
#import "CEGutterView.h"
#import "CETabBar.h"
#import "CETextView.h"

NS_ASSUME_NONNULL_BEGIN

// The editor's parts, shared with its completion category.
@interface CEEditorView () <NSTextViewDelegate, NSTextStorageDelegate> {
 @package
  CETextView *_text;
  NSScrollView *_scroll;
  CEGutterView *_gutter;
  NSView *_errorBar;
  NSTextField *_errorLabel;
  CECompletionListView *_list;
  CETabBar *_tabs;
  NSMutableArray<NSButton *> *_exports;
  NSButton *_import;
  NSArray<NSString *> *_exportTitles;
  NSString *_importTitle;
  CEGrammar *_grammar;
  NSTimer *_pause;
  // The word the completion list is completing.
  NSRange _word;
}
@end

// The completion list: it follows the word at the caret, takes the arrows,
// Return, Tab and Escape while it shows, and inserts the pick in place of the
// word.
@interface CEEditorView (Completion)
- (void)updateList;
- (void)updateListAsked:(BOOL)asked;
- (void)hideList;
- (BOOL)handleListKey:(NSEvent *)event;
- (void)accept:(CECompletion *)completion;
@end

@interface CEEditorView ()
- (void)layOut;
@end

// The buttons at the tab strip's right: the host's exports, copied to the
// pasteboard, and its import, handed what the pasteboard holds.
@interface CEEditorView (Strip)
- (NSButton *)stripButtonTitled:(NSString *)title action:(SEL)action;
@end

NS_ASSUME_NONNULL_END
