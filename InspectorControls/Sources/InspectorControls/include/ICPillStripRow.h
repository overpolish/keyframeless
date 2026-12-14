/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

#import "ICFadingScrollView.h"

NS_ASSUME_NONNULL_BEGIN

// An inspector row choosing one of a list of words: pills in one line ending
// on the value edge, running back to the value column, past which they
// scroll sideways, fading at an end with more beyond, the chosen one lit in the host's accent
// (ICInspectorButton.h), leaving the host's keyframe gutter free for its own
// controls, as for a keyframed custom parameter. The row shows and reports
// choices; reading and writing them stays with the plugin.
@interface ICPillStripRow : NSView
- (instancetype)initWithLabel:(NSString *)label;
@property(nonatomic, readonly) NSTextField *titleLabel;
@property(nonatomic, readonly) ICFadingScrollView *scrollView;
// The pills' titles; setting different ones rebuilds the pills.
@property(nonatomic, copy) NSArray<NSString *> *titles;
@property(nonatomic, readonly, copy) NSArray<NSButton *> *pills;
// The lit pill, -1 for none. Setting it reports nothing and scrolls the pill
// into view, so a strip following the playhead keeps the chosen word showing.
@property(nonatomic) NSInteger selectedIndex;
@property(nonatomic, getter=isEnabled) BOOL enabled;
// Called when the user picks a pill, with its index.
@property(nonatomic, copy, nullable) void (^onPick)(NSUInteger index);
@end

NS_ASSUME_NONNULL_END
