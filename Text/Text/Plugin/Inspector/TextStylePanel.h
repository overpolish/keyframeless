/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import AppKit;
@import InspectorControls;
@import ShaderSupport;
@import simd;

#import "TextLook.h"
#import "TextStyleSlots.h"

NS_ASSUME_NONNULL_BEGIN

// The Style panel's contents: the text's Size, then what the clip's template
// offers to adjust (TextExposure.h), one group's controls at a time, chosen
// from a column of tabs down its left, each the group's symbol beside its
// title; a template offering nothing shows Size under a heading instead. Each control is
// one of the inspector's own rows: a colour well, which opens the colour
// panel, and hex field for a colour, a slider for a number, a switch, and X
// and Y sliders for a point in ems, with Final Cut Pro's keyframe controls at
// its right (ICKeyframeControls). On a keypose the diamond is amber, and its
// menu offers Delete Keyframe and the keypose's In and Out (KFKeyposeMenu.h).
// A keyframed control has its timing strip under its rows (KFTimingStrip.h).
//
// The tabs run down a column at its left, so they stay put while it asks to
// be as tall as the tab shown, eased there as tabs change and strips come
// and go, up to TextStylePanelMostHeight, past which the controls scroll.
@interface TextStylePanel : NSView
- (instancetype)initWithFrame:(NSRect)frame;
// Shows `look`'s offered controls: rebuilt when the controls offered change,
// otherwise only their values updated, so a row being edited stays put.
- (void)showLook:(TextLook *)look;
@property(nonatomic, readonly, nullable) TextLook *look;
// Called with a control's new value, as its shader receives it, when the user
// changes it: the layer's place in the stack and the control.
@property(nonatomic, copy, nullable) void (^onEdit)(NSUInteger layerIndex, SSParameter *parameter, simd_float4 value);
// Called when the user presses one of a control's keyframe controls.
@property(nonatomic, copy, nullable) void (^onKeyframe)(NSUInteger layerIndex, SSParameter *parameter, ICKeyframePart part);
// Called with a change to the control's keypose at `seconds`: a choice of In
// or Out from its menu, which stays open for more, or a length set on its
// timing strip; its undo step's name and the change.
@property(nonatomic, copy, nullable) void (^onKeyposeChoice)
    (NSUInteger layerIndex, SSParameter *parameter, double seconds, NSString *undoName, KFPose *_Nullable (^change)(KFPose *keypose));
// Called to delete the control's keypose at `seconds`, from its menu.
@property(nonatomic, copy, nullable) void (^onDeleteKeypose)(NSUInteger layerIndex, SSParameter *parameter, double seconds);
// Called to move the control's keypose at `from` to `to`, from its strip.
@property(nonatomic, copy, nullable) void (^onMoveKeypose)(NSUInteger layerIndex, SSParameter *parameter, double from, double to);
// Called to put the playhead at `seconds`, from a strip.
@property(nonatomic, copy, nullable) void (^onSeek)(double seconds);
// The value `parameter` shows: for the Text group's Size, the size last
// shown (showTextSize:), else the look's.
- (simd_float4)valueOfParameter:(SSParameter *)parameter layer:(NSUInteger)layerIndex;
// Shows the text's size in the Text group's Size row.
- (void)showTextSize:(double)size;
// Shows each keyframed control's keyposes, by its key (TextStyleControlKey),
// against the playhead at `playhead` in seconds: whether it is on one, within
// half of a `frame`, and which way there are more.
- (void)showKeyframes:(NSDictionary<NSString *, NSArray<KFKeypose *> *> *)keyframes at:(double)playhead frame:(double)frame;
// The clip's span on the clock keyframes sit on, which the strips show.
- (void)showClipFrom:(double)start to:(double)end;
// The size the panel asks for: the tab shown, beside the tab column, and a
// call when it changes, animated when it should ease there.
@property(nonatomic, readonly) NSSize preferredSize;
@property(nonatomic, copy, nullable) void (^onPreferredSize)(NSSize size, BOOL animated);
// The layer whose controls show, by its title: set to bring a tab back, nil
// or an unknown title for the first; reported through onSelectGroup when the
// user picks a tab.
@property(nonatomic, copy, nullable) NSString *selectedGroup;
@property(nonatomic, copy, nullable) void (^onSelectGroup)(NSString *title);
// For tests: every control row, layer by layer front first, each control's
// keyframe controls in the same order, the tab bar (nil with fewer than two
// layers), and the heading or empty state above the rows.
@property(nonatomic, readonly) NSArray<NSView *> *rows;
@property(nonatomic, readonly) NSArray<ICKeyframeControls *> *keyframeControls;
// Each control's timing strip, shown under its rows while it is keyframed.
@property(nonatomic, readonly) NSArray<KFTimingStrip *> *timingStrips;
@property(nonatomic, readonly, nullable) ICTabBar *tabBar;
@property(nonatomic, readonly, nullable) NSView *placeholder;
@end

static const CGFloat TextStylePanelMostHeight = 600;

NS_ASSUME_NONNULL_END
