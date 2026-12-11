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
