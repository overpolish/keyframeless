/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// An SF Symbol over a line of text, centred in its frame in the inspector's
// label colour, where a list or grid has nothing to show.
@interface ICEmptyState : NSView
- (instancetype)initWithSymbolName:(NSString *)symbolName;
@property(nonatomic, copy) NSString *message;
@end

NS_ASSUME_NONNULL_END
