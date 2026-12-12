/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The line numbers beside the text: a flipped strip drawing the number of
// each visible line (lines do not wrap, so one fragment a line), the error
// line in red. The editor redraws it on every edit and scroll.
@interface CEGutterView : NSView
@property(nonatomic, weak) NSTextView *textView;
@property(nonatomic) NSInteger errorLine;
@end

NS_ASSUME_NONNULL_END
