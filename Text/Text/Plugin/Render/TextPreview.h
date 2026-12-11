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

NS_ASSUME_NONNULL_END
