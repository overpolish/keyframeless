/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

// Paints one mask of `scene`, sized by `layer` where the paint needs one,
// for a region of the output into a
// one-byte-a-pixel mask whose first row is the region's bottom edge, the row
// order of the Metal textures FxPlug hands over. `frame` is the frame's size
// at full resolution, the space the scene is in; `image` and `region` are in
// the host's pixel space, y up, where `image` is the whole frame as rendered,
// perhaps at a reduced resolution, and `region` the part of it the mask
// covers. Every region of a frame paints the same scene, so tiles join
// without seams. The mask is cleared first, so a nil scene yields an empty
// one.
BOOL TextRasterize(TextScene *_Nullable scene, TextPaint paint, TextLayer *_Nullable layer, CGSize frame, CGRect image,
                   CGRect region, uint8_t *coverage, size_t bytesPerRow);

// Softens a mask in place so its edges spread about `radius` pixels, close to
// a Gaussian. Pixels past the mask count as empty, so the caller paints a
// margin of TextBlurReach(radius) around what it keeps.
void TextBlurMask(uint8_t *coverage, size_t width, size_t height, size_t bytesPerRow, CGFloat radius);

// How far TextBlurMask reaches in whole pixels: up to two more than
// `radius`, which it rounds up in thirds.
size_t TextBlurReach(CGFloat radius);

NS_ASSUME_NONNULL_END
