/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextLook.h"

NS_ASSUME_NONNULL_BEGIN

// A look as JSON, the form a clip's Look parameter and a template manifest
// hold it in. Reading is lenient: a missing or unreadable field takes its
// default, lengths are kept in range and layers of unknown kinds are dropped,
// so one bad field never loses the rest. Layers run back to front:
//
//   {"allCaps": false,
//    "layers": [
//      {"kind": "background", "shape": "block" | "lines", "color": "#0000009e", "padding": 0.2, "radius": 0.15},
//      {"kind": "shadow", "color": "#00000066", "angle": 180, "distance": 0.1, "softness": 0.18},
//      {"kind": "glow", "color": "#ffd60a", "radius": 0.35},
//      {"kind": "outline", "color": "#000000", "width": 0.05},
//      {"kind": "face"}],
//    "accent": {"font": "InstrumentSerif-Italic", "scale": 1.3, "color": "#ffd60a"},
//    "arrangement": "lines" | "stack" | "staircase", "step": 1,
//    "motion": {"in": PHASE, "words": PHASE, "hold": PHASE, "out": PHASE},
//    "motionBlur": "blend" | "smear" | "off"}
//
// A look without "layers" has the face alone; one without "accent" sets no
// words apart; an accent without "color" takes the clip's Color; one without
// "motionBlur" blends, which is right for any motion.
//
// PHASE is {"whole": [TRACK], "word": [TRACK], "character": CHARACTERS}, where
// CHARACTERS is {"cycle": [[TRACK], ...], "spreadMs": 300, "order": "forward" |
// "backward" | "middle" | "random"}, the characters taking the cycle's sets in
// turn (TextMotion.h), and TRACK is
// {"property": "opacity" | "scale" | "offsetX" | "offsetY" | "rotate" | "rotateX" | "rotateY",
//  "keyframes": [{"atMs": 0, "value": 0, "easing": "ease-out", "overshoot": 2}]},
// easing one of linear, ease-in, ease-out, ease-in-out and back-out; in the
// hold phase a TRACK carries "wave": {"shape": "sine" | "triangle" | "noise",
// "amplitude": 2, "periodMs": 1600, "staggerMs": 120} in place of keyframes.
// "words" is the Word by Word phase, each word's and its characters' tracks as
// it is said, with no "whole" (TextMotion.h). A layer's own "motion" moves its controls
// (TextLayerMotion.h).

// "#rrggbb" or "#rrggbbaa", in either case.
BOOL TextColourFromHex(id _Nullable hex, TextColour *colour);
NSString *TextHexFromColour(TextColour colour);

// The arrangements' names in JSON and the Creator, indexed by arrangement.
NSArray<NSString *> *TextArrangementNames(void);
// The motion blurs' names in JSON, indexed by TextMotionBlur.
NSArray<NSString *> *TextMotionBlurNames(void);

@interface TextLook (JSON)
+ (instancetype)lookWithJSONObject:(nullable id)object;
// The plain look for an empty or unreadable string.
+ (instancetype)lookWithJSONString:(nullable NSString *)string;
@property(nonatomic, readonly) NSDictionary<NSString *, id> *JSONObject;
@property(nonatomic, readonly) NSString *JSONString;
@end

@interface TextMotion (JSON)
+ (instancetype)motionWithJSONObject:(nullable id)object;
@property(nonatomic, readonly) NSDictionary<NSString *, id> *JSONObject;
@end

NS_ASSUME_NONNULL_END
