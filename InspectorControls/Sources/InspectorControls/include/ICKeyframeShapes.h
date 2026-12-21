/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "ICKeyframeControls.h"

NS_ASSUME_NONNULL_BEGIN

// The keyframe diamond, `half` from its centre to each point.
NSBezierPath *ICKeyframeDiamond(NSPoint centre, CGFloat half);

// Fills the keyframe glyph about `centre`, or strokes it `width` wide: its
// left half `arrival`'s shape, its right half `departure`'s, in the current
// colour, as keyframe controls and timing strips draw a keyframe.
void ICKeyframeDrawGlyph(NSPoint centre, CGFloat half, ICKeyframeEdge arrival, ICKeyframeEdge departure, CGFloat width);

NS_ASSUME_NONNULL_END
