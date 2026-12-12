/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The editor's text view: Tab indents by two spaces, Return keeps the line's
// indent, and while a completion list shows, the arrow keys, Return, Tab and
// Escape go to it first. Nothing it inserts is auto-corrected.
@interface CETextView : NSTextView
// Return YES to take the key: a completion list moving or accepting.
@property(nonatomic, copy, nullable) BOOL (^keyHandler)(NSEvent *event);
@end

NS_ASSUME_NONNULL_END
