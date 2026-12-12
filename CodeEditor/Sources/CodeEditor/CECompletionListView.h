/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

#import "CECompletion.h"

NS_ASSUME_NONNULL_BEGIN

// The completion list: one row a completion, its name in the text colour and
// its detail dimmed, the selected row highlighted. A click accepts a row.
@interface CECompletionListView : NSView
@property(nonatomic, copy) NSArray<CECompletion *> *completions;
@property(nonatomic) NSUInteger selected;
@property(nonatomic, copy, nullable) void (^onAccept)(CECompletion *completion);
// The size it needs for its completions.
@property(nonatomic, readonly) NSSize fittingSize;
@end

NS_ASSUME_NONNULL_END
