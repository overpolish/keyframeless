/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <simd/simd.h>

@import RenderSupport;

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

// One straight piece of a pen stroke, in frame space, two RGBA32Float texels
// as the shaders read it: where it runs from and to, then where it starts
// along all the strokes and how much of them it is, both as fractions of
// their whole length, and half the letter's thickness at either end.
typedef struct {
  simd_float2 from, to;
  float start, length;
  simd_float2 radius;
} TextStrokeSegment;

// Segments past this many are left out: their numbers must fit two bytes.
static const NSUInteger TextStrokeSegmentLimit = 65534;

// The pen strokes of `scene`'s text for `region` of a frame rendered as
// `image`, in the row order of TextRaster.h, for a layer that writes the text
// as a pen would. `segments` receives every straight piece of the strokes in
// the order a pen draws them, reading order, each word's moving with it.
// `coverage`, a byte a pixel, holds the strokes drawn thin, for a distance
// field to find the nearest stroke from any pixel; `earliest` and `latest`,
// two bytes a pixel, the number of the segment drawn there, counting from 1,
// so the shaders can measure the exact distance to it. Where strokes cross,
// `earliest` keeps the segment the pen reaches first and `latest` the one it
// reaches last, so a pixel near a crossing measures both strokes. `owner`,
// two floats a pixel, holds where along the strokes the pen writes each
// pixel and how much that changes a frame pixel on, negated for strokes
// traced from outlines, -1 where nothing is written (TextStrokeOwners.h);
// given `shape`, TextRaster.h's plane of the same region, every pixel of the
// glyphs is written and the traced ones smoothed. The strokes are
// TextGlyphStrokes's, for any font. All four planes are cleared first.
BOOL TextRasterizeStrokes(TextScene *_Nullable scene, CGSize frame, CGRect image, CGRect region, const uint8_t *_Nullable shape,
                          uint8_t *coverage, uint16_t *earliest, uint16_t *latest, simd_float2 *owner,
                          NSData *_Nullable *_Nonnull segments);

// The strokes drawn thin over `region` and measured, for TextInputs.h, `reach`
// pixels out: every pixel's distance to the stroke segments nearest it, the
// earliest and latest where strokes cross, and their numbers (`field`); the
// segment table (`table`); and where along the strokes the pen writes each
// pixel (`owner`). `shape` is TextRaster.h's plane of the same region. The
// field is kept in 32 bits a channel so the numbers come through exactly; its
// second channel measures the same strokes again to carry the latest.
BOOL TextMeasureStrokes(TextScene *scene, CGSize frame, CGRect image, CGRect region, const uint8_t *shape, RSMetal *metal,
                        id<MTLCommandBuffer> commands, float reach, id<MTLTexture> _Nullable *_Nonnull field,
                        id<MTLTexture> _Nullable *_Nonnull table, id<MTLTexture> _Nullable *_Nonnull owner);

NS_ASSUME_NONNULL_END
