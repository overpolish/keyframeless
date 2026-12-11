/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import "TextLayout.h"

NS_ASSUME_NONNULL_BEGIN

// Draws the coverage of `layout` for one output tile into a one-byte-a-pixel
// mask whose first row is the tile's bottom edge, the row order of the Metal
// textures FxPlug hands over. `frame` is the frame's size at full resolution,
// the space the layout is in; `image` and `tile` are in the host's pixel
// space, y up, where `image` is the whole frame as rendered, perhaps at a
// reduced resolution, and `tile` the part of it the mask covers. Every tile of
// a frame draws the same layout, so tiles join without seams. The mask is
// cleared first, so a nil layout yields an empty tile.
BOOL TextRasterizeTile(TextLayout *_Nullable layout, CGSize frame, CGRect image, CGRect tile, uint8_t *coverage,
                       size_t bytesPerRow);

NS_ASSUME_NONNULL_END
