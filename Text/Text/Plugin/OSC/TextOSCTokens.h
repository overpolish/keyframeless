/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <simd/simd.h>

// The on-screen control's look, named by role. Sizes are screen points, which
// become surface pixels through the host's backingScaleFactor. Colours are
// sRGB in straight alpha, the way the host composites the control
// (docs/host/on-screen-controls.md). These move to a shared package once a
// second plugin draws controls in the same language.

// The line around content: thin and light, with a dark edge beyond it on each
// side so it reads over any footage, and slightly rounded corners.
static const CGFloat TextOSCLineWidth = 1;
static const CGFloat TextOSCEdgeWidth = 1;
static const CGFloat TextOSCCornerRadius = 4;

// Space between content and the line around it. The host shows the picture a
// render behind the control while the canvas zooms (docs/host/rendering.md),
// so a line that hugs the glyphs lets an edge such as a T's bar cross it until
// the render catches up.
static const CGFloat TextOSCMargin = 6;

static const simd_float4 TextOSCLineColour = {1, 1, 1, 1};
static const simd_float4 TextOSCEdgeColour = {0, 0, 0, 0.45f};

// What is being edited: under the pointer or being dragged. The Keyframeless
// orange of the icon, #FF5000. Controls change state rather than animate,
// because the host redraws them only on pointer events.
static const simd_float4 TextOSCActiveColour = {1, 80 / 255.0f, 0, 1};
