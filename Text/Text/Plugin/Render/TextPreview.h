/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>

#import "TextState.h"
#import "TextTemplate.h"

NS_ASSUME_NONNULL_BEGIN

// `state` as the render draws it, from the same masks, for a frame `frame`
// pixels at full resolution shown `pixels` big, over transparency: what the
// template gallery and the Creator show. Composited on the CPU, since a
// preview has no host tile to draw into. NULL when the image cannot be made.
CGImageRef _Nullable TextPreviewCreateImage(TextState *state, CGSize frame, CGSize pixels) CF_RETURNS_RETAINED;

// `text` in `textTemplate`'s style at `size` frame pixels, in the middle of
// the frame and standing still, as a gallery tile shows it.
TextState *TextPreviewState(TextTemplate *textTemplate, NSString *text, CGFloat size);

// `state` moved so its box sits in the middle of a picture shaped like
// `aspect`, with `frame` set to a frame zoomed until the box and everything
// its look reaches fill `fill` of it, at most four times in either direction
// from a 1080-high frame, so a short word and a stacked line both show whole.
TextState *TextPreviewFitted(TextState *state, CGSize aspect, CGFloat fill, CGSize *frame);

NS_ASSUME_NONNULL_END
