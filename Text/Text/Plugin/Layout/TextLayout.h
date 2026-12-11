/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

#import "TextStyle.h"

NS_ASSUME_NONNULL_BEGIN

// Where the text sits, decided once so the render and the on-screen control
// agree. Frame space is the frame's own pixels at full resolution: origin at
// its bottom-left corner, y up, `frame` wide and high. `position` is the
// text's centre as a fraction of the frame from its bottom-left corner, the
// convention of FxPlug point parameters.

// The text's box in frame space: as wide as its longest line and as tall as
// its lines, centred on `position`. CGRectNull for empty text.
CGRect TextLayoutBox(NSString *text, TextStyle *style, CGSize frame, CGPoint position);

// The area drawing the text can mark in frame space: its box grown by enough
// for glyphs that overhang their typographic bounds and for anti-aliasing.
// CGRectNull for empty text.
CGRect TextLayoutDrawBounds(NSString *text, TextStyle *style, CGSize frame, CGPoint position);

// Draws the text into `context`, whose current transform maps frame space to
// the context's pixels.
void TextLayoutDraw(NSString *text, TextStyle *style, CGSize frame, CGPoint position, CGContextRef context);

NS_ASSUME_NONNULL_END
