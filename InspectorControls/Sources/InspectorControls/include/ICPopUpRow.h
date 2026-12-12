/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "ICFormRow.h"

NS_ASSUME_NONNULL_BEGIN

// A labelled pop-up of titles. Showing a title the items lack adds it as an
// extra item, as a value no preset makes shows "Custom".
@interface ICPopUpRow : ICFormRow
- (instancetype)initWithLabel:(NSString *)label items:(NSArray<NSString *> *)items;
@property(nonatomic, readonly) NSPopUpButton *popUp;
@property(nonatomic, copy) NSString *selection;
@property(nonatomic, copy, nullable) void (^onChange)(NSString *selection);
@end

NS_ASSUME_NONNULL_END
