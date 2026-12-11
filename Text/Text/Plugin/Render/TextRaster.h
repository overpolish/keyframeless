/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Draws `text` for one output tile into a premultiplied RGBA8 buffer whose
// first row is the tile's bottom edge, the row order of the Metal textures
// FxPlug hands over. `image` and `tile` are in the host's pixel space, y up,
// where `image` is the whole frame and `tile` the part of it the buffer
// covers; `position` places the text as TextLayout describes. Every tile of a
// frame draws the same layout, so tiles join without seams. The buffer is
// cleared first, so empty text yields a transparent tile.
BOOL TextRasterizeTile(NSString *text, CGPoint position, CGRect image, CGRect tile, void *pixels,
                       size_t bytesPerRow);

NS_ASSUME_NONNULL_END
