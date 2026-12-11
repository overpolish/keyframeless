/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>
#import <simd/simd.h>

#import "RSMetal.h"

NS_ASSUME_NONNULL_BEGIN

// A premultiplied RGBA8 picture drawn on the CPU, stored bottom row first like
// the textures FxPlug hands over (docs/host/coordinates.md).
typedef struct {
  const void *pixels;
  NSUInteger width, height, bytesPerRow;
} RSRaster;

// Clears `output` and copies `raster` into it with the raster's bottom-left
// pixel at `origin`, in texture pixels counted from the first row. Only the
// raster's own area is uploaded and drawn, so a small picture costs the same
// in any size of output. The copy is a draw rather than a blit, so it lands in
// whatever pixel format the output has. A raster with no pixels only clears.
// Waits for the GPU and returns whether the work completed.
BOOL RSDrawRaster(RSMetal *metal, id<MTLTexture> output, RSRaster raster, simd_uint2 origin, NSString *label);

NS_ASSUME_NONNULL_END
