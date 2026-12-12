/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <simd/simd.h>

#import "TextStrokes.h"

NS_ASSUME_NONNULL_BEGIN

// Fills the owner plane of TextRasterizeStrokes from its `count` segments,
// already in the order the pen draws them, `traced` saying for each whether
// it was traced from an outline, and `shape`, TextRaster.h's plane of the
// glyphs, four bytes a pixel with all the glyphs first.
//
// Each pixel a segment covers with its thickness takes where along the
// strokes the first segment to reach it is nearest, and how much that
// changes a frame pixel on; every other pixel of the glyphs takes the owner
// of the nearest covered one, so each part of a letter is written with the
// stroke it joins. A traced owner carries its change negated. A traced
// stroke only roughly follows a heavy letter, so traced owners are then
// blurred through the glyphs over about a stroke's thickness, and the
// pockets that leaves raised to the moment they touch what is written: the
// pen's front becomes one smooth curve sweeping through the letter, growing
// only from ink already written, with no part of it appearing at once.
void TextStampOwners(const TextStrokeSegment *segment, const uint8_t *traced, NSUInteger count, CGAffineTransform toRegion,
                     size_t width, size_t height, simd_float2 *owner, const uint8_t *_Nullable shape);

NS_ASSUME_NONNULL_END
