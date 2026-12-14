/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

#import "ICFadingScrollView.h"
#import "ICKeyframeButton.h"

NS_ASSUME_NONNULL_BEGIN

// An inspector row choosing one of a list of words: pills in one line from
// the value column to the value edge, scrolling sideways and fading at an end
// with more beyond, the chosen one lit in the host's accent
// (ICInspectorButton.h), and a keyframe button in the host's keyframe
// gutter. The row shows and reports choices; reading and writing them stays
// with the plugin.
@interface ICPillStripRow : NSView
- (instancetype)initWithLabel:(NSString *)label;
@property(nonatomic, readonly) NSTextField *titleLabel;
@property(nonatomic, readonly) ICFadingScrollView *scrollView;
@property(nonatomic, readonly) ICKeyframeButton *keyframeButton;
// The pills' titles; setting different ones rebuilds the pills.
@property(nonatomic, copy) NSArray<NSString *> *titles;
@property(nonatomic, readonly, copy) NSArray<NSButton *> *pills;
// The lit pill, -1 for none. Setting it reports nothing and scrolls the pill
// into view, so a strip following the playhead keeps the chosen word showing.
@property(nonatomic) NSInteger selectedIndex;
@property(nonatomic, getter=isEnabled) BOOL enabled;
// Called when the user picks a pill, with its index.
@property(nonatomic, copy, nullable) void (^onPick)(NSUInteger index);
// Called when the user presses the keyframe button.
@property(nonatomic, copy, nullable) void (^onKeyframe)(void);
@end

NS_ASSUME_NONNULL_END
