/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A bar of tabs along the bottom of a panel, as a phone's navigation bar: each
// tab an SF Symbol over its title, sharing the bar's width, the selected one
// in white on a fill of the host's accent (ICInspectorTokens.accentMatchingHost)
// that slides over when the user picks another, and the rest in the label
// colour. The fill takes the tab's whole share of the bar, its top corners
// rounded and, at the bar's ends, its outer bottom corners rounded by
// outerCornerRadius to follow the corners of a panel it sits in. A symbol macOS does not know shows the
// fallback symbol instead, so a mistyped name still leaves a tab to click.
@interface ICTabBar : NSView
// Each tab's title and symbol name; selecting the first by default.
- (void)setTitles:(NSArray<NSString *> *)titles symbols:(NSArray<NSString *> *)symbols;
@property(nonatomic, readonly) NSArray<NSButton *> *tabs;
@property(nonatomic) NSUInteger selectedIndex;
// The radius of the corners the bar's bottom ones sit in; 0 by default.
@property(nonatomic) CGFloat outerCornerRadius;
// Called when the user picks a tab, not when selectedIndex is set.
@property(nonatomic, copy, nullable) void (^onSelect)(NSUInteger index);
@end

// The bar's height and the symbol a tab shows when its own is unknown.
static const CGFloat ICTabBarHeight = 50;
extern NSString *const ICTabBarFallbackSymbol;

NS_ASSUME_NONNULL_END
