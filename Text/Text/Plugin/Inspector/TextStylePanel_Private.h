/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextStylePanel.h"

NS_ASSUME_NONNULL_BEGIN

// The panel's side margin, where its header's title starts.
static const CGFloat TextStylePanelInset = 14;

// One row and what it edits: a control, or one axis of a point's.
@interface TextStyleBinding : NSObject
@property(nonatomic) NSUInteger layerIndex;
@property(nonatomic) SSParameter *parameter;
@property(nonatomic) NSInteger axis;
@property(nonatomic) NSView *row;
@end

// A control's keyframe controls and the control they key.
@interface TextStyleKeyframes : NSObject
@property(nonatomic) NSUInteger layerIndex;
@property(nonatomic) SSParameter *parameter;
@property(nonatomic, copy) NSString *key;
@property(nonatomic, getter=isSwitch) BOOL switchControl;
@property(nonatomic) ICKeyframeControls *controls;
@end

@interface TextStylePanel ()
@property(nonatomic, readonly) NSMutableArray<NSView *> *rowViews;
@property(nonatomic, readonly) NSMutableArray<TextStyleBinding *> *bindings;
@property(nonatomic, readonly) NSMutableArray<TextStyleKeyframes *> *keyframes;
// The animated controls' keyposes and the playhead, as last shown.
@property(nonatomic, copy) NSDictionary<NSString *, NSArray<KFKeypose *> *> *keyframeLists;
@property(nonatomic) double textSize;
@property(nonatomic) double playhead, frameSeconds;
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
// Adds `parameter`'s controls in the column at the right of its rows, which
// run from `top` to `bottom` of `view`, over the rows, which reach past them.
- (void)addKeyframeControlsFor:(SSParameter *)parameter
                         layer:(NSUInteger)layerIndex
                        inView:(NSView *)view
                         width:(CGFloat)width
                           top:(CGFloat)top
                        bottom:(CGFloat)bottom;
- (void)showKeyframeStates;
@end

NS_ASSUME_NONNULL_END
