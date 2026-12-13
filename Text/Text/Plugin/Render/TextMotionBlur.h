/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import RenderSupport;

#import "TextScene.h"
#import "TextState.h"

NS_ASSUME_NONNULL_BEGIN

// How many samples a frame's exposure needs, as Screenwide's compositor
// counts them for travel: none when, between the shutter opening on `opened`
// and closing on `closed`, no word travelled 1.5 pixels, so the frame is drawn
// sharp; else enough that consecutive samples land under a pixel apart, from
// TextExposureSamplesFewest to TextExposureSamplesMost. `pixels` is how many
// of the host's pixels a frame pixel covers. Unlike Screenwide, a word that
// only fades takes no samples: the average of a frame's fade is its opacity
// partway through, which no eye tells from the frame's own, and sampling it
// cost a fading frame many whole renders.
NSUInteger TextExposureSamples(TextScene *opened, TextScene *closed, CGFloat pixels);
extern const NSUInteger TextExposureSamplesFewest, TextExposureSamplesMost;

// Renders `state` as TextRenderScene does, with motion blur: a frame whose
// text moves while its shutter is open (TextTiming's exposure, the time
// since the frame before) is drawn at every sample across the exposure, each
// a whole render of the layers at that moment, and the samples averaged, so
// the text smears along the path it took and anything a layer animates
// smears with it. What a layer moves by itself, such as a mark sliding to the
// said word, a label's tail drawing out or the pen writing, it blurs within
// its own pass from the exposure it is given (iExposure in TextShaderHost.h),
// so that never needs the frame drawn again. A frame where nothing moves, a still, or a GPU
// that cannot average renders draws once, sharp.
BOOL TextRenderExposed(TextState *state, CGSize frame, CGRect image, CGRect tile, RSMetal *metal, id<MTLTexture> output,
                       NSError **error);

NS_ASSUME_NONNULL_END
