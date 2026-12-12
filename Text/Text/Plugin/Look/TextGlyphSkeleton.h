/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Image steps for finding the centre lines of a glyph drawn into a mask of
// `width` by `height` pixels, row 0 at the top, 1 inside the glyph and 0
// outside, with at least a pixel of 0 around the edge.

// How far each pixel inside lies from the nearest pixel outside, in pixels,
// into `radius`; 0 outside.
void TextDistanceInside(const uint8_t *mask, size_t width, size_t height, float *radius);

// Thins `mask` in place to lines one pixel wide down the middle of its
// shapes, keeping each shape's ends and connections.
void TextThin(uint8_t *mask, size_t width, size_t height);

// Removes the short branches thinning leaves running into a shape's corners,
// any that end within about the shape's thickness, `radius`, of the line
// they leave.
void TextPruneSpurs(uint8_t *mask, size_t width, size_t height, const float *radius);

// The lines of a thinned mask as runs of pixel centres, CGPoints of column
// and row, each following its line through crossings the straightest way.
// Lines a pixel or two long beside a longer one are left out; a shape whose
// line is that short, such as a dot, keeps it.
NSArray<NSData *> *TextTraceLines(const uint8_t *mask, size_t width, size_t height);

NS_ASSUME_NONNULL_END
