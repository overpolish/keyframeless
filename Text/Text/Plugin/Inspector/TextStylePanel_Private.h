/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextStylePanel.h"

NS_ASSUME_NONNULL_BEGIN

// One row and what it edits: a control, or one axis of a point's.
@interface TextStyleBinding : NSObject
@property(nonatomic) NSUInteger layerIndex;
@property(nonatomic) SSParameter *parameter;
@property(nonatomic) NSInteger axis;
@property(nonatomic) NSView *row;
@end

@interface TextStylePanel ()
@property(nonatomic, readonly) NSMutableArray<NSView *> *rowViews;
@property(nonatomic, readonly) NSMutableArray<TextStyleBinding *> *bindings;
@end

// Each control's rows and the values they show (TextStylePanel+Rows.m).
@interface TextStylePanel (Rows)
// The rows editing `parameter` of the look's layer `layerIndex`, bound so
// showValueOf: updates them and their edits reach onEdit.
- (NSArray<NSView *> *)rowsFor:(SSParameter *)parameter layer:(NSUInteger)layerIndex;
- (void)showValueOf:(TextStyleBinding *)binding;
@end

NS_ASSUME_NONNULL_END
