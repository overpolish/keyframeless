/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// An inspector row of switches side by side, each on or off by itself: titled
// buttons (ICInspectorButton.h), lit in the host's accent while on, the last
// ending on the inspector's value edge. The row shows and reports the
// switches; reading and writing them stays with the plugin.
@interface ICToggleRow : NSView
- (instancetype)initWithLabel:(NSString *)label titles:(NSArray<NSString *> *)titles;
@property(nonatomic, readonly) NSTextField *titleLabel;
@property(nonatomic, readonly, copy) NSArray<NSButton *> *buttons;
@property(nonatomic, getter=isEnabled) BOOL enabled;
- (BOOL)isOnAtIndex:(NSUInteger)index;
// Shows a switch without reporting it, as a refresh from the host does.
- (void)setOn:(BOOL)on atIndex:(NSUInteger)index;
// Called when the user flips a switch, with its index and new state.
@property(nonatomic, copy, nullable) void (^onToggle)(NSUInteger index, BOOL on);
@end

NS_ASSUME_NONNULL_END
