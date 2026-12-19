/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextStyleSlotValue.h"

@class TextLook;

NS_ASSUME_NONNULL_BEGIN

// Keyframes for the Style panel's controls. Final Cut Pro shows only the
// parameters a title's template published when it was applied, and keeps a
// parameter out of Video Animation while it is hidden in the inspector
// (docs/host/parameters.md), so a control's keyframes live in a slot: one of
// TextStyleSlotCount custom parameters registered hidden and published, from
// TextParameterStyleSlotFirst. Keyframing a control claims a free slot, which
// is named for the control and shown, with a row zero points tall, so it has
// its own Video Animation entry and nothing in the inspector. When all its
// keyframes are removed the slot is freed. Style Slots, a hidden string,
// lists the claimed slots, so a frame reads only those.
static const NSUInteger TextStyleSlotCount = 128;

// The claimed slots, in the order they were claimed.
NSArray<NSNumber *> *TextStyleSlotsClaimed(id<PROAPIAccessing> apiManager);

// Sets `look`'s animated controls at `time`, each interpolated between its
// slot's keyframes. Lists keyframes, so never on the main thread, where that
// can stall the host; records each slot's keyframes for the inspector.
void TextStyleSlotsApply(id<PROAPIAccessing> apiManager, CMTime time, TextLook *look);

// Sets `look`'s animated controls to their slots' values at `time` as the host
// holds them, which the inspector can read.
void TextStyleSlotsApplyHeld(id<PROAPIAccessing> apiManager, CMTime time, TextLook *look);

// The slot holding control `key`, or 0.
UInt32 TextStyleSlotHolding(id<PROAPIAccessing> apiManager, CMTime time, NSString *key);

// Keyframes control `key` at `time` with `value`: in its slot, or in a free
// one it claims, named `name`. Returns the slot, or 0 when none is free or the
// host refuses. Inside a host action.
UInt32 TextStyleSlotKeyframe(id<PROAPIAccessing> apiManager, CMTime time, NSString *key, NSString *name, simd_float4 value);

// Each animated control's keyframe times in seconds, in order, as the renderer
// last listed them; empty before it has. Inside a host action.
NSDictionary<NSString *, NSArray<NSNumber *> *> *TextStyleSlotsKeyframeTimes(id<PROAPIAccessing> apiManager, CMTime time);

// The clip's frame in seconds. A slot's keyframes sit on the template's own
// frames, stretched over the clip (parameters.md), so a keyframe is at the
// playhead when within half of one.
double TextStyleSlotsFrame(id<PROAPIAccessing> apiManager);

// Deletes control `key`'s keyframe at `time`, found among the times the
// renderer listed, as listing them here could stall the host. Returns whether
// there was one. Inside a host action.
BOOL TextStyleSlotDeleteKeyframe(id<PROAPIAccessing> apiManager, CMTime time, NSString *key);

// Whether the renderer has found claimed `slot` without keyframes, in a count
// begun more than a second after its claim, as the host adds a keyframe a
// little after it is asked: the user removed them all, so it can be freed.
BOOL TextStyleSlotLostKeyframes(id<PROAPIAccessing> apiManager, UInt32 slot);

// Frees `slot`: empty, unnamed, hidden and off the claimed list. Inside a host
// action.
void TextStyleSlotRelease(id<PROAPIAccessing> apiManager, CMTime time, UInt32 slot);

// Shows and names the claimed slots whose controls `look` offers and hides
// the rest, keeping their keyframes, as the template changes or a project
// opens. Inside a host action.
void TextStyleSlotsFollowLook(id<PROAPIAccessing> apiManager, CMTime time, TextLook *look);

NS_ASSUME_NONNULL_END
