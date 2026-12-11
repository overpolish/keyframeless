/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>
#import <simd/simd.h>

#import "RSMetal.h"

NS_ASSUME_NONNULL_BEGIN

// A coverage mask drawn on the CPU, one byte a pixel, stored bottom row first
// like the textures FxPlug hands over (docs/host/coordinates.md).
typedef struct {
  const uint8_t *coverage;
  NSUInteger width, height, bytesPerRow;
} RSMask;

// Clears `output` and fills `mask` into it in `colour` with the mask's
// bottom-left pixel at `origin`, in texture pixels counted from the first row.
// `colour` is straight-alpha RGBA in the output's colour space; the output
// receives it premultiplied by alpha and coverage. Only the mask's own area is
// uploaded and drawn, so a small mask costs the same in any size of output,
// and the fill is a draw, so it lands in whatever pixel format the output has.
// A mask with no pixels only clears. Waits for the GPU and returns whether the
// work completed.
BOOL RSDrawMask(RSMetal *metal, id<MTLTexture> output, RSMask mask, simd_uint2 origin, simd_float4 colour,
                NSString *label);

NS_ASSUME_NONNULL_END
