/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextMotion.h"

NS_ASSUME_NONNULL_BEGIN

// Named ways of coming on and going off, for the Creator's pop-ups. "None"
// moves nothing.
NSArray<NSString *> *TextMotionPresetNames(BOOL out);
// The phase a preset names; the empty phase for an unknown name.
TextMotionPhase *TextMotionPreset(NSString *name, BOOL out);
// The preset `phase` is, or nil when it matches none, as a hand-written
// template's may not.
NSString *_Nullable TextMotionPresetName(TextMotionPhase *phase, BOOL out);

NS_ASSUME_NONNULL_END
