/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <simd/simd.h>

// The look of every plugin's on-screen controls, named by role. Sizes are
// screen points, which become surface pixels through the host's
// backingScaleFactor. Colours are sRGB in straight alpha, the way the host
// composites a control (docs/host/on-screen-controls.md).

// The line around content: thin and light, with a dark edge beyond it on each
// side so it reads over any footage, and slightly rounded corners. A box with
// corner handles keeps square corners, so each disc sits on a true corner.
static const CGFloat OSCLineWidth = 1;
static const CGFloat OSCEdgeWidth = 1;
static const CGFloat OSCCornerRadius = 4;

// Space between content and the line around it. The host shows the picture a
// render behind the control while the canvas zooms (docs/host/rendering.md),
// so a line that hugs the content lets an edge such as a T's bar cross it
// until the render catches up.
static const CGFloat OSCMargin = 6;

static const simd_float4 OSCLineColour = {1, 1, 1, 1};
static const simd_float4 OSCEdgeColour = {0, 0, 0, 0.45f};

// Handles: discs on corners and pills lying along sides, filled in the line
// colour with the same dark edge. The pointer catches a handle this far
// outside its shape. A side too short on screen to hold its pill clear of the
// corner discs shows none, so the corners stay easy to grab.
static const CGFloat OSCCornerHandleDiameter = 8;
static const CGFloat OSCSideHandleLength = 12;
static const CGFloat OSCSideHandleThickness = 6;
static const CGFloat OSCHandleHitReach = 4;
static const CGFloat OSCSideHandleMinimumSide = OSCSideHandleLength + 2 * OSCCornerHandleDiameter + 8;

// What is being edited: under the pointer or being dragged. The Keyframeless
// orange of the icon, #FF5000. Controls change state rather than animate,
// because the host redraws them only on pointer events.
static const simd_float4 OSCActiveColour = {1, 80 / 255.0f, 0, 1};

// Editing in place: a steady white caret, since the host cannot redraw for a
// blink, and FCP's own text selection, pale blue at half strength
// (docs/host/on-screen-controls.md), so content stays readable through it.
static const CGFloat OSCCaretWidth = 2;
static const simd_float4 OSCCaretColour = {1, 1, 1, 1};
static const simd_float4 OSCSelectionColour = {0.7f, 0.7f, 1, 0.5f};
