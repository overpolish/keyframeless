/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import AppKit;
@import ShaderSupport;
@import simd;

#import "TextLook.h"

NS_ASSUME_NONNULL_BEGIN

// The Style panel's contents: what the clip's template offers to adjust
// (TextExposure.h), a heading for each layer that offers any and a row for
// each of its controls, in the inspector's own rows: a colour well and hex
// field for a colour, a slider for a number, a switch, and X and Y sliders
// for a point in ems. With nothing offered it says so. It scrolls when the
// controls run past its height.
@interface TextStylePanel : NSScrollView
- (instancetype)initWithFrame:(NSRect)frame;
// Shows `look`'s offered controls: rebuilt when the controls offered change,
// otherwise only their values updated, so a row being edited stays put.
- (void)showLook:(TextLook *)look;
// Called with a control's new value, as its shader receives it, when the user
// changes it: the layer's place in the stack and the control.
@property(nonatomic, copy, nullable) void (^onEdit)(NSUInteger layerIndex, SSParameter *parameter, simd_float4 value);
// The look shown, nil before the first.
@property(nonatomic, readonly, nullable) TextLook *look;
// The headings and rows, top to bottom, for tests.
@property(nonatomic, readonly) NSArray<NSView *> *rows;
@end

NS_ASSUME_NONNULL_END
