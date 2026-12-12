/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>
#import <simd/simd.h>

#import "RSMetal.h"

NS_ASSUME_NONNULL_BEGIN

// Encodes into `field`, an RGBA16Float or RGBA32Float texture the size of
// `coverage`, how far each pixel lies, in pixels, from the shape in
// `coverage`'s channel `channels.x` (into red) and `channels.y` (into blue):
// 0 inside it, under half a pixel across a partly covered edge pixel, and the
// distance from the nearest pixel at least half covered beyond it, up to
// `reach`, which a pixel further away or a channel with no shape reads. Green
// and alpha take what `values`, the same size, holds in the same channels at
// that nearest shape pixel, 0 with no shape, so whatever is drawn around a
// shape can take on a property of the part it surrounds. Jump flooding finds
// the nearest pixel in a handful of passes whatever the shape, at most one
// pass per doubling of `reach`.
BOOL RSEncodeDistanceField(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> coverage,
                           id<MTLTexture> values, simd_uint2 channels, float reach, id<MTLTexture> field);

// Encodes a copy of `source` into `destination` with its first pixel at
// `origin`, as a draw so it lands in whatever pixel format the destination
// has; the rest of the destination is cleared. A premultiplied linear source
// copied into an 8-bit destination that does not encode itself is encoded
// with the sRGB curve on the way, as an 8-bit host buffer holds sRGB; a float
// or sRGB-format destination takes the values as they are.
BOOL RSEncodeCopy(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source,
                  id<MTLTexture> destination, simd_uint2 origin);

// Whether RSEncodeCopy encodes into a destination of `format`.
BOOL RSCopyEncodesSRGB(MTLPixelFormat format);

NS_ASSUME_NONNULL_END
