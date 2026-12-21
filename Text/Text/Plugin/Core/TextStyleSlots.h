/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import PoseLanes;
@import ShaderSupport;

#import "TextParameters.h"

@class TextLook;
@class TextExposedGroup;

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

// The Style panel's Text group's place in place of a layer's: controls of the
// text itself, which the panel shows ahead of the look's layers.
static const NSUInteger TextStyleTextGroup = NSUIntegerMax;
// The text's size as the Style panel offers it, 8 to 400 points as the
// corner handles drag it, kept in Text's Size parameter until keyframed.
SSParameter *TextStyleSizeParameter(void);
// The groups the Style panel shows: Text, then the look's
// (TextExposedGroups).
NSArray<TextExposedGroup *> *TextStyleGroups(TextLook *look);
// Size as its slot animates it (TextStyleSlotControl).
KFSlotControl *TextStyleSizeControl(void);
// `size` at `time`, Size's slot's value once Size is keyframed. Size's slot
// overrides Text's Size parameter, which keeps the size from before it was
// keyframed.
double TextStyleSlotsSize(id<PROAPIAccessing> apiManager, CMTime time, double size);

// A control's key: its layer's place in the look's stack and its uniform, or
// `text` for the Text group's.
NSString *TextStyleControlKey(NSUInteger layerIndex, NSString *uniform);

// `parameter` of `look`'s layer `layerIndex` as its slot animates it: named
// for the layer's title and its own label, or its label alone in the Text
// group, one number for a number or switch,
// two for a point and four for a colour, a switch changing at its keyposes.
KFSlotControl *TextStyleSlotControl(TextLook *_Nullable look, NSUInteger layerIndex, SSParameter *parameter);

// `value`, as the shader receives it, as a slot keys it.
NSArray<NSNumber *> *TextStyleSlotValues(KFSlotControl *control, simd_float4 value);

// Sets `look`'s keyframed controls to their slots' values at `time`.
void TextStyleSlotsApply(id<PROAPIAccessing> apiManager, CMTime time, TextLook *look);

// Shows and names the claimed slots whose controls `look` offers and hides
// the rest, keeping their keyframes, as the template changes or a project
// opens. Inside a host action.
void TextStyleSlotsFollowLook(id<PROAPIAccessing> apiManager, TextLook *look);

NS_ASSUME_NONNULL_END
