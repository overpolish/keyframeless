/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The base of the label-and-control rows forms are built from (ICColorRow,
// ICPopUpRow): a label at the inspector's label inset and a control from the
// label column the inspector uses at the row's width, one row high, laid out
// again whenever the row's width changes, whether its frame is set directly or
// by constraints.
@interface ICFormRow : NSView
- (instancetype)initWithLabel:(NSString *)label;
@property(nonatomic, readonly) NSTextField *titleLabel;
// Where the control starts and how wide it may run.
@property(nonatomic, readonly) CGFloat controlX;
@property(nonatomic, readonly) CGFloat controlWidth;
// For subclasses: place the controls; called whenever the width changes.
- (void)layOutControls;
@end

NS_ASSUME_NONNULL_END
