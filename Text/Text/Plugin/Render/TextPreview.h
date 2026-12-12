/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>

@import RenderSupport;

#import "TextState.h"
#import "TextTemplate.h"

NS_ASSUME_NONNULL_BEGIN

// `state` as the render draws it, through the same layers on the GPU, for a
// frame `frame` pixels at full resolution shown `pixels` big, over
// transparency: what the template gallery and the Creator show. NULL when the
// image cannot be made.
CGImageRef _Nullable TextPreviewCreateImage(TextState *state, CGSize frame, CGSize pixels) CF_RETURNS_RETAINED;

// The GPU previews draw on: the system's default one with the plug-in's
// library, unless tests supply their own.
RSMetal *_Nullable TextPreviewMetal(void);
void TextPreviewUseMetal(RSMetal *metal);

// `text` in `textTemplate`'s style at `size` frame pixels, in the middle of
// the frame and standing still, as a gallery tile shows it.
TextState *TextPreviewState(TextTemplate *textTemplate, NSString *text, CGFloat size);

// `state` moved so its box, with any points its layers declare, sits in the
// middle of a picture shaped like `aspect`, with `frame` set to a frame
// zoomed until they, with room for an outline and glow around them, fill
// `fill` of it, at most four times in either direction
// from a 1080-high frame, so a short word and a stacked line both show whole.
TextState *TextPreviewFitted(TextState *state, CGSize aspect, CGFloat fill, CGSize *frame);

NS_ASSUME_NONNULL_END
