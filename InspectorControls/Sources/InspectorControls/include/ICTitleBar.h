/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A row's title line, one inspector row high: its label at the inspector's
// label inset, an optional accessory such as a search field filling the
// space after it, and an optional button at the trailing inset, all centred
// on the line where the inspector's rows centre their labels.
@interface ICTitleBar : NSView
- (instancetype)initWithTitle:(NSString *)title accessory:(nullable NSView *)accessory button:(nullable NSButton *)button;
@property(nonatomic, readonly) NSTextField *titleLabel;
// A small rounded push button in the inspector's style, for the trailing
// slot.
+ (NSButton *)buttonWithTitle:(NSString *)title target:(nullable id)target action:(nullable SEL)action;
@end

NS_ASSUME_NONNULL_END
