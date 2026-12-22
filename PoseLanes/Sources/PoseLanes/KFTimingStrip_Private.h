/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import "KFTimingStrip.h"

NS_ASSUME_NONNULL_BEGIN

// The strip's inset from each end, so a keypose at the clip's edge shows whole.
static const CGFloat KFTimingStripInset = 6;

@interface KFTimingStrip ()
// The keypose a press landed on, or whose ramp start it took, or -1.
@property(nonatomic) NSInteger dragIndex;
// Whether the press took a ramp's start rather than a keypose.
@property(nonatomic) BOOL draggingRamp;
// Whether the pointer has travelled far enough to be a drag.
@property(nonatomic) BOOL dragged;
// Whether the press is scrubbing the playhead.
@property(nonatomic) BOOL scrubbing;
@property(nonatomic) NSPoint pressPoint;
// The dragged keypose's time, or the dragged ramp's start, as previewed.
@property(nonatomic) double dragTime;
@property(nonatomic, readwrite) NSInteger hoverRamp;
@end

NS_ASSUME_NONNULL_END
