/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

// The pen strokes of `scene`'s text for `region` of a frame rendered as
// `image`, in the row order of TextRaster.h, for a layer that writes the text
// as a pen would. `coverage`, a byte a pixel, holds the strokes drawn thin;
// `progress`, two bytes a pixel, how far along all the strokes the pen is
// there, in reading order, from 0 where the first stroke starts to 65535 where
// the last one ends; `direction`, two bytes a pixel, which way the stroke
// runs there in frame space, from 0 for level through 32768 for upright to
// 65535 just short of level again. Where strokes cross, the one drawn first
// is kept, so a crossing shows as soon as the pen first reaches it. Each
// word's strokes move with it. Glyphs in a family with no stroke font
// (TextStrokeFont.h) give no strokes. All three are cleared first.
BOOL TextRasterizeStrokes(TextScene *_Nullable scene, CGSize frame, CGRect image, CGRect region, uint8_t *coverage,
                          uint16_t *progress, uint16_t *direction);

NS_ASSUME_NONNULL_END
