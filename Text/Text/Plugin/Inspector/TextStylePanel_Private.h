/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextStylePanel.h"

NS_ASSUME_NONNULL_BEGIN

// The panel's side margin, where its header's title starts, and the space
// above and below its rows.
static const CGFloat TextStylePanelInset = 14, TextStylePanelMargin = 8;

// The column a control's keyframe controls sit in at the right.
static const CGFloat TextStyleKeyframeColumn = ICKeyframeControlsWidth + 6;

// An inspector row leaves room on the left for the host's link badges and on
// the right for its keyframe controls, which the panel draws in a column of
// its own, so each row is widened past both: its label starts `inset` in, the
// panel's margin or beside a column of tabs the tabs' inset, and its values
// end at the keyframe column.
static inline NSRect TextStyleRowFrame(CGFloat width, CGFloat inset, CGFloat y) {
  CGFloat x = inset - ICInspectorLabelInset;
  return NSMakeRect(x, y, width - TextStylePanelInset - TextStyleKeyframeColumn - x - ICInspectorValueEdge(0), ICInspectorRowHeight);
}

// One row and what it edits: a control, or one axis of a point's.
@interface TextStyleBinding : NSObject
@property(nonatomic) NSUInteger layerIndex;
@property(nonatomic) SSParameter *parameter;
@property(nonatomic) NSInteger axis;
@property(nonatomic) NSView *row;
@end

// A control's rows, keyframe controls and timing strip, and the control they
// key.
@interface TextStyleKeyframes : NSObject
@property(nonatomic) NSUInteger layerIndex;
@property(nonatomic) SSParameter *parameter;
@property(nonatomic, copy) NSString *key;
@property(nonatomic, getter=isSwitch) BOOL switchControl;
@property(nonatomic, copy) NSArray<NSView *> *rows;
@property(nonatomic) ICKeyframeControls *controls;
@property(nonatomic) KFTimingStrip *strip;
@property(nonatomic, nullable) NSTrackingArea *trackingArea;
@end

// One group's rows, drawn from the top: its controls in order, from `top`,
// their labels and strips `inset` in from the left.
@interface TextStyleGroupView : NSView
@property(nonatomic) CGFloat top, inset;
@property(nonatomic, readonly) NSMutableArray<TextStyleKeyframes *> *entries;
@end

@interface TextStylePanel ()
@property(nonatomic, readonly) NSMutableArray<NSView *> *rowViews;
@property(nonatomic, readonly) NSMutableArray<TextStyleBinding *> *bindings;
@property(nonatomic, readonly) NSMutableArray<TextStyleKeyframes *> *keyframes;
// The animated controls' keyposes and the playhead, as last shown.
@property(nonatomic, copy) NSDictionary<NSString *, NSArray<KFKeypose *> *> *keyframeLists;
@property(nonatomic) double textSize;
@property(nonatomic) double playhead, frameSeconds, clipStart, clipEnd;
// Reports the size the panel asks for, as its contents change.
- (void)reportSizeAnimated:(BOOL)animated;
@end

// Each control's rows and the values they show (TextStylePanel+Rows.m).
@interface TextStylePanel (Rows)
// The rows editing `parameter` of the look's layer `layerIndex`, bound so
// showValueOf: updates them and their edits reach onEdit.
- (NSArray<NSView *> *)rowsFor:(SSParameter *)parameter layer:(NSUInteger)layerIndex;
- (void)showValueOf:(TextStyleBinding *)binding;
// Whether `layerIndex` is a layer of the look shown or the Text group.
- (BOOL)showsLayer:(NSUInteger)layerIndex;
@end

// Each control's keyframe controls (TextStylePanel+Keyframes.m).
@interface TextStylePanel (Keyframes)
// Adds `parameter`'s rows to `view` with its keyframe controls, in the column
// at the right of its rows, over the rows, which reach past them, and its
// timing strip, shown while it is keyframed.
- (void)addControl:(SSParameter *)parameter layer:(NSUInteger)layerIndex rows:(NSArray<NSView *> *)rows inView:(TextStyleGroupView *)view;
// Lays `view`'s controls out from its top, each strip shown under its rows,
// easing them there when `animated`.
- (void)stackGroup:(TextStyleGroupView *)view animated:(BOOL)animated;
- (void)showKeyframeStates;
// The index of the control's keypose on the playhead, or NSNotFound.
- (NSUInteger)keyposeOn:(TextStyleKeyframes *)entry;
- (nullable NSMenu *)keyposeMenuFor:(TextStyleKeyframes *)entry at:(NSUInteger)index;
@end

NS_ASSUME_NONNULL_END
