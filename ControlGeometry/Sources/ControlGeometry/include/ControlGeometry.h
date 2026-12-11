/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#include <CoreGraphics/CGGeometry.h>
#include <simd/simd.h>

// Geometry for on-screen controls that does not depend on the host: the
// mapping from canvas pixels to a Metal pass, the quad a shaped control is
// drawn on, and margins kept constant on screen. Canvas space is the drawing
// surface's pixels with y up (docs/host/on-screen-controls.md).

#ifdef __cplusplus
extern "C" {
#endif

// A canvas point in normalized device coordinates for a pass into the
// control's texture, whose first row is the canvas's bottom, so canvas y = 0
// is normalized y = +1.
simd_float2 ControlNormalizedFromCanvas(CGPoint canvas, CGSize surface);

// Two triangles, in normalized device coordinates, covering `corners` and
// `reach` canvas pixels around them: the area a distance-field shader needs
// to draw a line round those corners with its anti-aliasing.
void ControlCoveringQuad(const CGPoint corners[4], CGFloat reach, CGSize surface, simd_float2 quad[6]);

// `rect`, in a layer's own frame pixels, grown by `margin` canvas pixels on
// every side, so the margin looks the same at any zoom or layer scale.
// `origin`, `right` and `top` are where the rect's bottom-left, bottom-right
// and top-left corners land on the canvas. A rect the canvas squashes to
// nothing is returned unchanged.
CGRect ControlRectWithScreenMargin(CGRect rect, CGPoint origin, CGPoint right, CGPoint top, CGFloat margin);

// Signed distance from `point` to a capsule centred on `centre`: a stadium
// `length` long end to end along the unit vector `axis` and `thickness`
// across, with round ends. Negative inside. With `length` equal to
// `thickness` it is a disc.
CGFloat ControlCapsuleDistance(CGPoint point, CGPoint centre, CGPoint axis, CGFloat length, CGFloat thickness);

// Which of eight compass directions `direction` points nearest: 0 is +x, and
// they run anticlockwise, so 2 is +y, 4 is -x and 6 is -y. A zero vector is 0.
int ControlCompassPoint(CGPoint direction);

#ifdef __cplusplus
}
#endif
