/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import PoseLanes;
@import ShaderSupport;

#import "TextParameters.h"

@class TextLook;

NS_ASSUME_NONNULL_BEGIN

// Keyframes for the Style panel's controls, kept in PoseLanes slots
// (KFSlots.h): TextStyleSlotCount custom parameters registered hidden and
// published from TextParameterStyleSlotFirst, listed in Style Slots with the
// control each animates, such as `31=1:uColor`. A slot's row is zero points
// tall, so a keyframed control has its own Video Animation entry and nothing
// in the inspector.
static const NSUInteger TextStyleSlotCount = 128;

// Registers Text's slots with PoseLanes. Once, before any slot is read.
void TextStyleSlotsRegister(void);

// A control's key: its layer's place in the look's stack and its uniform.
NSString *TextStyleControlKey(NSUInteger layerIndex, NSString *uniform);

// `parameter` of `look`'s layer `layerIndex` as its slot animates it: named
// for the layer's title and its own label, one number for a number or switch,
// two for a point and four for a colour, a switch changing at its keyposes.
KFSlotControl *TextStyleSlotControl(TextLook *look, NSUInteger layerIndex, SSParameter *parameter);

// `value`, as the shader receives it, as a slot keys it.
NSArray<NSNumber *> *TextStyleSlotValues(KFSlotControl *control, simd_float4 value);

// Sets `look`'s keyframed controls to their slots' values at `time`.
void TextStyleSlotsApply(id<PROAPIAccessing> apiManager, CMTime time, TextLook *look);

// Shows and names the claimed slots whose controls `look` offers and hides
// the rest, keeping their keyframes, as the template changes or a project
// opens. Inside a host action.
void TextStyleSlotsFollowLook(id<PROAPIAccessing> apiManager, TextLook *look);

NS_ASSUME_NONNULL_END
