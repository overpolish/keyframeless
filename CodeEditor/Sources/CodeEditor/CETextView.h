/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The editor's text view: Tab indents by two spaces, Return keeps the line's
// indent, and while a completion list shows, the arrow keys, Return, Tab and
// Escape go to it first. Nothing it inserts is auto-corrected. Command-A, C,
// V, X, Z and Shift-Command-Z are taken as key equivalents, since a host's
// remote window may not route its menu's to the text.
@interface CETextView : NSTextView
// Return YES to take the key: a completion list moving or accepting.
@property(nonatomic, copy, nullable) BOOL (^keyHandler)(NSEvent *event);
// Where a paste reads from.
@property(nonatomic) NSPasteboard *pasteboard;
// Return YES to take pasted text instead of inserting it.
@property(nonatomic, copy, nullable) BOOL (^pasteHandler)(NSString *text);
@end

NS_ASSUME_NONNULL_END
