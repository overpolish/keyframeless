/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>

@import RenderSupport;

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

// How far around the glyphs their shapes are measured, in ems: as far as an
// outline, glow or shadow reaches. A distance past this reads far.
static const CGFloat TextInputReach = 2;

// Renders `scene`'s layers into `output`, whose pixels are `tile` of a frame
// `frame` big at full resolution rendered as `image`, both in the host's
// pixels, y up, the output's first row its bottom one. The glyphs are drawn
// on the CPU once into inputs covering where they land, their shapes measured
// on the GPU, then each layer's shader runs over the whole tile, reading what
// the layers below drew and replacing it. A layer whose shader does not
// compile is passed over. A nil scene clears the output. Waits for the GPU.
// Text's colours are sRGB, its own and every layer's; each is converted into
// `space`, the output's colour space, so the layers work in it, or passed as
// it is when `space` is NULL.
BOOL TextRenderScene(TextScene *_Nullable scene, CGSize frame, CGRect image, CGRect tile, CGColorSpaceRef _Nullable space,
                     RSMetal *metal, id<MTLTexture> output, NSError **error);

NS_ASSUME_NONNULL_END
