/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "ICFormRow.h"

NS_ASSUME_NONNULL_BEGIN

// A form row whose control is a push button, for an action that belongs with
// the rows around it rather than in a toolbar.
@interface ICButtonRow : ICFormRow
- (instancetype)initWithLabel:(NSString *)label title:(NSString *)title;
@property(nonatomic, readonly) NSButton *button;
@property(nonatomic, copy, nullable) void (^onPress)(void);
@end

NS_ASSUME_NONNULL_END
