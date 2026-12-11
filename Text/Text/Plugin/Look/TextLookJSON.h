/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextLook.h"

NS_ASSUME_NONNULL_BEGIN

// A look as JSON, the form a clip's Look parameter and a template manifest
// hold it in. Reading is lenient: a missing or unreadable field takes the
// plain look's value and lengths are kept in range, so one bad field never
// loses the rest. An effect is an object when on and null or absent when off:
//
//   {"allCaps": false,
//    "outline": {"color": "#000000", "width": 0.05},
//    "shadow": {"color": "#00000066", "angle": 180, "distance": 0.1, "softness": 0.18},
//    "glow": {"color": "#ffd60a", "radius": 0.35},
//    "background": {"shape": "block" | "lines", "color": "#0000009e", "padding": 0.2, "radius": 0.15},
//    "motion": {"in": PHASE, "out": PHASE}}
//
// PHASE is {"whole": [TRACK], "word": [TRACK], "wordDelayMs": 60}, and TRACK is
// {"property": "opacity" | "scale" | "offsetX" | "offsetY" | "rotate",
//  "keyframes": [{"atMs": 0, "value": 0, "easing": "ease-out", "overshoot": 2}]},
// easing one of linear, ease-in, ease-out, ease-in-out and back-out.

// "#rrggbb" or "#rrggbbaa", in either case.
BOOL TextColourFromHex(id _Nullable hex, TextColour *colour);
NSString *TextHexFromColour(TextColour colour);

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
