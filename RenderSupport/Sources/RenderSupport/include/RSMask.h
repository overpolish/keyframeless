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
  const uint8_t *_Nullable coverage;
  NSUInteger width, height, bytesPerRow;
} RSMask;

// One mask to fill: its bottom-left pixel lands at `origin`, in texture pixels
// counted from the output's first row, in `colour`, straight-alpha RGBA in
// the output's colour space.
typedef struct {
  RSMask mask;
  simd_uint2 origin;
  simd_float4 colour;
} RSMaskLayer;

// Clears `output` and fills each layer into it in order, each drawn over the
// ones before, premultiplied by its colour's alpha and its coverage. Only each
// mask's own area is uploaded and drawn, so small masks cost the same in any
// size of output, and the fills are draws, so they land in whatever pixel
// format the output has. A layer with no pixels draws nothing, and no layers
// only clear. Waits for the GPU and returns whether the work completed.
BOOL RSDrawMasks(RSMetal *metal, id<MTLTexture> output, const RSMaskLayer *_Nullable layers, NSUInteger count,
                 NSString *label);

NS_ASSUME_NONNULL_END
