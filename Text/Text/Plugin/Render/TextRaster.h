/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

// The glyph inputs every layer's shader reads, for `region` of a frame
// rendered as `image`: two RGBA images, four bytes a pixel, whose first row
// is the region's bottom edge, the row order of the Metal textures FxPlug
// hands over. Their channels are all the glyphs, the accented ones, the word
// being said and the word said before it. `shape` holds each one's coverage
// with every word that shows at full strength, which distance fields are
// measured from; `opacity` the opacity of the word covering each pixel, so
// shape times opacity is the glyphs as they show, and whatever is drawn
// around a glyph can fade with its word. `frame` is the frame's size at full
// resolution, the space the scene is in; `image` and `region` are in the
// host's pixels, y up. `words`, a byte a pixel, holds one more than the
// index of the word covering each pixel, up to 255, a pixel its smoothed edge
// touches included, and 0 between words, so a shader can treat words apart
// and a pixel near the glyphs can find its word. `characters`, given while
// the scene's characters move, holds the same for its characters, up to 255.
// All are cleared first, so a nil scene yields empty ones.
BOOL TextRasterizeInputs(TextScene *_Nullable scene, CGSize frame, CGRect image, CGRect region, uint8_t *shape,
                         uint8_t *opacity, uint8_t *words, uint8_t *_Nullable characters);

// A shader-readable texture holding `bytes`, `width` by `height` pixels of
// `format` packed `bytesPerPixel` apart. Nil when the GPU cannot make room.
id<MTLTexture> _Nullable TextUploadedTexture(id<MTLDevice> device, const void *bytes, NSUInteger width, NSUInteger height,
                                             MTLPixelFormat format, NSUInteger bytesPerPixel);

// The transform from frame space to a bitmap of `region`, `height` rows tall,
// whose first stored row is the region's bottom edge, as FxPlug textures are.
CGAffineTransform TextFrameToRegion(CGSize frame, CGRect image, CGRect region, size_t height);

NS_ASSUME_NONNULL_END
