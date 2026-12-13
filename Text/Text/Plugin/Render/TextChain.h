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
// on the GPU, and kept for later frames that hold still (TextInputs.h); then
// each layer's shader runs over the part of the tile within reach of the text,
// or the whole tile when a layer draws across the frame (TextLayer.h), reading what
// the layers below drew and replacing it. A layer whose shader does not
// compile is passed over. A nil scene clears the output. Waits for the GPU.
// The layers work in linear light, as Final Cut Pro's float buffers hold it:
// Text's colours, its own and every layer's, are sRGB and decoded with the
// sRGB curve on the way in, and an 8-bit output gets the result encoded back
// (RSEncodeCopy), as Mirage does.
BOOL TextRenderScene(TextScene *_Nullable scene, CGSize frame, CGRect image, CGRect tile, RSMetal *metal,
                     id<MTLTexture> output, NSError **error);

@class TextInputs;

// The same render encoded into `commands` without committing it, for a
// caller that runs several in turn on one queue or works on the picture
// further. `inputs` receives the glyph inputs it read, nil without a scene;
// `fresh` says they were drawn anew, so TextInputsKeep may keep them once
// `commands` has completed.
BOOL TextEncodeScene(TextScene *_Nullable scene, CGSize frame, CGRect image, CGRect tile, RSMetal *metal,
                     id<MTLCommandBuffer> commands, id<MTLTexture> output, TextInputs *_Nullable *_Nonnull inputs,
                     BOOL *fresh, NSError **error);

NS_ASSUME_NONNULL_END
