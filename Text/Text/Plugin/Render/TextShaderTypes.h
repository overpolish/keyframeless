/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#include <simd/simd.h>

// The text box outline the on-screen control draws, shared between the
// Objective-C side and the shaders so both lay the struct out the same way.
// Corners run around the box in canvas pixels; widths are in canvas pixels
// and colours are straight alpha.
typedef struct {
  simd_float2 corners[4];
  float lineWidth;
  float haloWidth;  // The dark edge beyond the line on each side.
  float hoverWidth; // The hover band beyond the line outwards; 0 when not hovered.
  simd_float4 lineColour;
  simd_float4 haloColour;
  simd_float4 hoverColour;
} TextControlBox;
