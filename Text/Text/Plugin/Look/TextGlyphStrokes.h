/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreText/CoreText.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// A point on a pen stroke and half the letter's thickness there.
typedef struct {
  CGPoint point;
  CGFloat radius;
} TextStrokePoint;

// The strokes a pen draws to write `glyph` of `font`, which shows
// `characters`, in the order it draws them: each a run of TextStrokePoints in
// ems from the glyph's origin, y up. A font with a stroke font
// (TextStrokeFont.h) gives its strokes. Any other is traced: down the middle
// of the glyph's outline, each line followed straight on through crossings,
// written top to bottom or left to right, loops anticlockwise from their top,
// the nearest stroke next and dots last. A glyph that will not trace is one
// stroke across its middle as thick as the glyph. Worked out once a font and
// glyph, whatever the size; empty for a glyph that draws nothing.
NSArray<NSData *> *TextGlyphStrokes(CTFontRef font, CGGlyph glyph, NSString *characters);

// Whether `font` gives `characters` real pen strokes, from a stroke font,
// rather than strokes traced from its outline.
BOOL TextGlyphHasPenStrokes(CTFontRef font, NSString *characters);

NS_ASSUME_NONNULL_END
