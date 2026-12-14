/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextMotion.h"

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, TextMotionPhaseKind) {
  TextMotionPhaseIn,
  TextMotionPhaseHold,
  TextMotionPhaseOut,
  TextMotionPhaseWords,
};

// Named ways of coming on, word by word as words are said too, holding and
// going off, for the Creator's pop-ups. "None" moves nothing.
NSArray<NSString *> *TextMotionPresetNames(TextMotionPhaseKind kind);
// The phase a preset names; the empty phase for an unknown name.
TextMotionPhase *TextMotionPreset(NSString *name, TextMotionPhaseKind kind);
// The preset `phase` is, or nil when it matches none, as a hand-written
// template's may not.
NSString *_Nullable TextMotionPresetName(TextMotionPhase *phase, TextMotionPhaseKind kind);

NS_ASSUME_NONNULL_END
