/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The strip of section tabs along the editor's top: one title a tab, the
// selected one lit, a click on another picking it.
@interface CETabBar : NSView
@property(nonatomic, copy) NSArray<NSString *> *titles;
@property(nonatomic) NSUInteger selected;
@property(nonatomic, copy, nullable) void (^onSelect)(NSUInteger index);
// Each tab's frame, for tests.
- (NSRect)frameOfTab:(NSUInteger)index;
@end

NS_ASSUME_NONNULL_END
