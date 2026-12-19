/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, ICKeyframeState) {
  // Not animated: the diamond shows only while `revealed`, to add one.
  ICKeyframeStateNone,
  // Animated, the playhead between keyframes: a dark outline, adding one.
  ICKeyframeStateBetween,
  // The playhead on a keyframe: filled amber, deleting it.
  ICKeyframeStateOn,
};

typedef NS_ENUM(NSInteger, ICKeyframePart) {
  ICKeyframePartPrevious,
  ICKeyframePartNext,
  ICKeyframePartDiamond,
};

// The keyframe controls Final Cut Pro's inspector shows beside a parameter,
// drawn to its measures: a previous and a next keyframe arrow, each shown
// while there is a keyframe that way, and a diamond, which adds a keyframe at
// the playhead or, on one, deletes it, lighter under the pointer and darker
// pressed, with a plus or a minus for what a click does. The view draws them;
// what they do is the host's (onPress).
@interface ICKeyframeControls : NSView
@property(nonatomic) ICKeyframeState state;
@property(nonatomic) BOOL hasPrevious, hasNext;
// Whether the pointer is over the parameter's row, which shows the diamond of
// a parameter not yet animated.
@property(nonatomic) BOOL revealed;
@property(nonatomic, copy, nullable) void (^onPress)(ICKeyframePart part);
// Whether `part` is drawn, and so answers a click.
- (BOOL)showsPart:(ICKeyframePart)part;
// A click on `part`, as the pointer makes one; nothing for a part not shown.
- (void)pressPart:(ICKeyframePart)part;
@end

// The controls' size: three 18-point glyphs, as the inspector draws them.
static const CGFloat ICKeyframeControlsWidth = 58, ICKeyframeControlsHeight = 18;

NS_ASSUME_NONNULL_END
