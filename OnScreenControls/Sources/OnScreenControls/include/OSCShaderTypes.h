/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#include <simd/simd.h>

// A box outline as the control's shader draws it, shared between the
// Objective-C side and the shaders so both lay the struct out the same way.
// Corners run bottom-left, bottom-right, top-right, top-left in canvas pixels;
// widths are canvas pixels and colours are straight alpha.
typedef struct {
  simd_float2 corners[4];
  float lineWidth;
  float edgeWidth;    // The dark edge beyond the line on each side.
  float cornerRadius; // The radius the line's centre turns each corner on.
  simd_float4 lineColour;
  simd_float4 edgeColour;
} OSCBoxShape;

// A handle as the control's shader draws it: a capsule `length` long along
// the unit vector `axis` and `thickness` across, centred on `centre`, all in
// canvas pixels. A disc has `length` equal to `thickness`. Colours are
// straight alpha.
typedef struct {
  simd_float2 centre;
  simd_float2 axis;
  float length;
  float thickness;
  float edgeWidth; // The dark edge outside the fill.
  simd_float4 fillColour;
  simd_float4 edgeColour;
} OSCHandleShape;

// A filled four-sided shape, such as a caret or a selection: corners in
// canvas pixels, bottom-left, bottom-right, top-right, top-left, filled in a
// straight-alpha colour with its edges anti-aliased.
typedef struct {
  simd_float2 corners[4];
  simd_float4 colour;
} OSCFillShape;
