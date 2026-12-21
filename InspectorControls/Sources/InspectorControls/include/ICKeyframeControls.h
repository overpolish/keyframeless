/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, ICKeyframeState) {
  // Not animated: a dark outline, adding one.
  ICKeyframeStateNone,
  // Animated, the playhead between keyframes: a dark outline, adding one.
  ICKeyframeStateBetween,
  // The playhead on a keyframe: filled amber, deleting it.
  ICKeyframeStateOn,
};

// How a keyframe's value arrives, the left half of its glyph, or leaves, the
// right half. Final Cut Pro's Video Animation draws a point for a steady move,
// round for a slow one and square for a hold; a spring's half bulges, a
// bounce's steps, and motion during a hold waves, wiggles evenly, or wanders
// as a handheld camera does.
typedef NS_ENUM(NSInteger, ICKeyframeEdge) {
  ICKeyframeEdgePoint,
  ICKeyframeEdgeRound,
  ICKeyframeEdgeSquare,
  ICKeyframeEdgeSpring,
  ICKeyframeEdgeBounce,
  ICKeyframeEdgeWave,
  ICKeyframeEdgeWiggle,
  ICKeyframeEdgeHandheld,
};

typedef NS_ENUM(NSInteger, ICKeyframePart) {
  ICKeyframePartPrevious,
  ICKeyframePartNext,
  ICKeyframePartDiamond,
};

// The keyframe controls Final Cut Pro's inspector shows beside a parameter,
// drawn to its measures: a previous and a next keyframe arrow, each shown
// while there is a keyframe that way, and a diamond, which adds a keyframe at
// the playhead or, on one, deletes it. With the pointer over the parameter's
// row the diamond shows a plus or a minus for what a click does, lighter, and
// darker pressed. The view draws them; what they do is the host's (onPress).
@interface ICKeyframeControls : NSView
@property(nonatomic) ICKeyframeState state;
@property(nonatomic) BOOL hasPrevious, hasNext;
// On a keyframe, the halves of the diamond: points, a diamond, by default.
@property(nonatomic) ICKeyframeEdge arrival, departure;
// Whether the pointer is over the parameter's row, which shows what the
// diamond does.
@property(nonatomic) BOOL revealed;
@property(nonatomic, copy, nullable) void (^onPress)(ICKeyframePart part);
// The menu a right click or Control-click on the diamond opens, or nil for
// none.
@property(nonatomic, copy, nullable) NSMenu *_Nullable (^diamondMenu)(void);
// Whether `part` is drawn, and so answers a click.
- (BOOL)showsPart:(ICKeyframePart)part;
// A click on `part`, as the pointer makes one; nothing for a part not shown.
- (void)pressPart:(ICKeyframePart)part;
@end

// The controls' size: three 18-point glyphs, as the inspector draws them.
static const CGFloat ICKeyframeControlsWidth = 58, ICKeyframeControlsHeight = 18;

NS_ASSUME_NONNULL_END
