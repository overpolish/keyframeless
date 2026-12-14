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
// 0 inside it, under half a pixel across a partly covered edge pixel, and
// beyond it the distance to the edge of the nearest pixel at least half
// covered, which lies past that pixel's centre by its coverage less half a
// pixel, up to `reach`, which a pixel further away or a channel with no shape
// reads. Green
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

// Encodes into `field`'s red channel how far each pixel inside the shape in
// `coverage`'s channel `channel` lies from its edge, in pixels, the way
// RSEncodeDistanceField measures outside it: 0 outside, under half a pixel
// across a partly covered edge pixel, and the distance from the nearest
// pixel at most half covered further in, up to `reach`. Taken from the
// distance outside, it makes a signed distance, negative inside.
BOOL RSEncodeInsideDistanceField(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> coverage, uint32_t channel,
                                 float reach, id<MTLTexture> field);

// Encodes `top`, premultiplied linear, laid over `under` into `destination`,
// all three the same size: a picture drawn over the host's own image. `under`
// is read as the destination holds colour, so for an 8-bit destination that
// RSEncodeCopy would encode, it is decoded from sRGB, the two are mixed in
// linear light, and the result encoded again.
BOOL RSEncodeOver(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> top, id<MTLTexture> under,
                  id<MTLTexture> destination);

// Encodes `source`, the host's own image, into `destination`, a float texture
// the same size, in premultiplied linear light, for shaders that sample it: an
// 8-bit image of a format RSEncodeCopy would encode into is decoded from
// sRGB, and any other is copied as it reads.
BOOL RSEncodeLinearCopy(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source, id<MTLTexture> destination);

// Whether RSEncodeCopy encodes into a destination of `format`.
BOOL RSCopyEncodesSRGB(MTLPixelFormat format);

// Encodes adding `source` times `weight` into `sum`, the same size, or
// replacing what `sum` held when `first`: renders of one picture at several
// moments, each weighed 1 / count, average into `sum`, as motion blur does.
// `sum` is written in place, so its format must allow reading and writing in
// one kernel, as RGBA16Float does on GPUs with read-write texture tier 2. NO
// when the GPU cannot.
BOOL RSEncodeAccumulate(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source, id<MTLTexture> sum,
                        float weight, BOOL first);

// How RSEncodeDownsample gathers a block of pixels into one.
typedef NS_ENUM(uint32_t, RSDownsampleMode) {
  RSDownsampleAverage,
  RSDownsampleMax,
  RSDownsampleCentre,
};

// Encodes `source` reduced by a whole `factor` into `destination`: destination
// pixel (x, y) gathers the factor-by-factor block of source pixels from
// `origin` + (x, y) * factor, which may start before the source or run past
// it, where it reads nothing. Averaging suits coverage, the largest value
// opacity, and the centre pixel labels such as word numbers, which do not
// average.
BOOL RSEncodeDownsample(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source, simd_int2 origin,
                        uint32_t factor, RSDownsampleMode mode, id<MTLTexture> destination);

// Where a picture's pixels sit for RSEncodeSmear: pixel (x, y) covers the
// place (x + 0.5, y + 0.5) * pixel + origin. The owners texture spans
// `ownerFrame` (x, y, width, height) of the space `ownerMap` and `ownerShift`
// move a place into, an affine map as (a, b, c, d) and (tx, ty, 0, 0); the
// identity when the owners lie in the picture's own space.
typedef struct {
  simd_float2 pixel, origin;
  simd_float4 ownerFrame;
  simd_float4 ownerMap, ownerShift;
} RSSmearPlacement;

// Encodes `source` smeared into `destination`, the same size, along how its
// content moved while a shutter was open: one picture's worth of motion blur
// for content that moved rigidly. Each pixel follows one of `motions`, the one
// `owners` names in green as index / 255 where the pixel falls inside it, or
// motion 0. `claims`, nil or a texture the size of `source`, names one in red
// the same way for content drawn apart from the shape `owners` was measured
// from, such as an extrusion running off a letter towards another: it
// decides for a pixel more than one of the owners' pixels from that shape, as
// their red measures, where it names one, naming motion `claimShift` further
// on than its number, so claims can name motions the owners do not. A motion is two simd_float4, (a, b, c, d) and (tx, ty, 0, 0),
// the affine map from where content is at the end to where it was at the
// start. Each pixel averages the source along the way from it to where its
// content ended up, so content leaves a trail it covered for part of the time,
// in steps under a pixel apart, up to 256, as samples further apart would
// catch thin lines such as outlines only now and then. Overlapping or turning content smears only what the one
// picture shows of it.
BOOL RSEncodeSmear(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source, id<MTLTexture> owners,
                   id<MTLTexture> _Nullable claims, uint32_t claimShift, RSSmearPlacement placement, NSData *motions,
                   id<MTLTexture> destination);

NS_ASSUME_NONNULL_END
