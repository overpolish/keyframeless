/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A checkbox heading a group of rows it turns on, at the label inset in the
// inspector's heading type, one row high.
@interface ICSwitchRow : NSView
- (instancetype)initWithTitle:(NSString *)title;
@property(nonatomic, readonly) NSButton *checkbox;
@property(nonatomic, getter=isOn) BOOL on;
@property(nonatomic, copy, nullable) void (^onChange)(BOOL on);
@end

NS_ASSUME_NONNULL_END
