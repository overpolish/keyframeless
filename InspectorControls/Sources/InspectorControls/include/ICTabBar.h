/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A bar of tabs along the bottom of a panel, as a phone's navigation bar: each
// tab an SF Symbol over its title, sharing the bar's width, the selected one
// in white on a rounded fill of the host's accent
// (ICInspectorTokens.accentMatchingHost) that slides over when the user picks
// another, and the rest in the label colour. A symbol macOS does not know shows the
// fallback symbol instead, so a mistyped name still leaves a tab to click.
@interface ICTabBar : NSView
// Each tab's title and symbol name; selecting the first by default.
- (void)setTitles:(NSArray<NSString *> *)titles symbols:(NSArray<NSString *> *)symbols;
@property(nonatomic, readonly) NSArray<NSButton *> *tabs;
@property(nonatomic) NSUInteger selectedIndex;
// Called when the user picks a tab, not when selectedIndex is set.
@property(nonatomic, copy, nullable) void (^onSelect)(NSUInteger index);
// A column down a panel's side instead, as a sidebar lists its places: each
// tab a row, its symbol left of its title, stacked from the top, so the tabs
// stay put however tall the panel grows. ICTabBarSidebarWidth wide; the
// fills start ICTabBarSideInset in from its left and run to its right edge,
// so the controls beside it can start the same distance past it, and the
// symbols line up with text ICTabBarSideInset + 6 in from the panel's edge.
@property(nonatomic, getter=isVertical) BOOL vertical;
// The height a vertical bar's tabs take.
@property(nonatomic, readonly) CGFloat verticalHeight;
@end

// The bar's height and a vertical bar's width, and the symbol a tab shows
// when its own is unknown.
static const CGFloat ICTabBarHeight = 50, ICTabBarSidebarWidth = 112, ICTabBarSideInset = 8;
// The height of each tab in a vertical bar, its first starting right at the
// bar's top.
static const CGFloat ICTabBarRowHeight = 30;
extern NSString *const ICTabBarFallbackSymbol;

NS_ASSUME_NONNULL_END
