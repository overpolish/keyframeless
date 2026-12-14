/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <simd/simd.h>

@import ShaderSupport;

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

// What every layer's shader is given, beyond its own controls. Lengths and
// positions are frame pixels at full resolution, y up from the frame's
// bottom-left corner, as `fragCoord` is, whatever resolution the host renders
// at. In GLSL:
//
//   iResolution, iTime, iDuration    the frame's size; seconds into and length of the clip
//   iInEnd, iOutStart                when the clip's in motion has finished and its out
//                                    motion starts, in seconds; far before and after the
//                                    clip on a still or with that motion switched off
//   iExposure                        how long the shutter is open, in seconds up to iTime;
//                                    0 on a sharp frame. A layer whose drawing moves with
//                                    time blurs itself across it:
//   exposureSteps(travel), exposureShare(i, steps), exposureTimeAt(i, steps)
//                                    how many moments to draw something that moved
//                                    `travel` frame pixels at, how far through the
//                                    exposure each is, 0 as the shutter opened and 1 at
//                                    iTime, and its time, to average; one, at iTime, when
//                                    it holds still
//   rampAverage(from, to)            the mean of clamp(x, 0, 1) as x runs evenly from
//                                    `from` to `to`: a reveal sliding along at a steady
//                                    pace, blurred in one go
//   strokeWrittenOver(p, from, upTo) strokeWritten blurred while the pen goes from
//                                    `from` to `upTo`
//   iEm, iOutline, iPixel            the type size; the look's outline width; frame pixels per output pixel
//   iOpacity                         the whole text's opacity
//   iBox                             the text's box at rest: x, y, width, height, from
//                                    cap height to the baseline, out to descenders and
//                                    accents where a line has them
//   iLineCount, iLine(i)             the lines' boxes at rest, the same way, at most 16
//   iTextColor, iAccentColor, iSaidColor, iAccentApart, iSaidApart
//                                    the face's colours, straight alpha, and whether
//                                    accented and said words take their own
//   iHasSaid, iSaidWord, iSaidFrom, iSaidTo, iSaidLine, iSaidSince, iSaidOpacity
//                                    the word being said, its index (-1 for none), and
//                                    the one before at rest (boxes; baselines and type
//                                    sizes in iSaidLine as from baseline, from em, to
//                                    baseline, to em), seconds since the said word was
//                                    said, and its opacity
//   saidSlide(arrive), saidCross(arrive), saidFade(arrive)
//                                    a mark `arrive` of the way, 0 to 1, from the word
//                                    before to the said word, which its shader reads from
//                                    a control its Word by Word track moves (saidValue):
//                                    how far it has slid along the line, how far it has
//                                    crossed over to a said word on another line (drawn
//                                    at mix(from, to, slide) with 1 - cross of its opacity
//                                    and at the said word with cross), and how far a glow
//                                    has come up. Each is 1, and cross 0, with no word
//                                    said before. A mark moving while the shutter is open
//                                    draws itself at exposureSteps moments, each
//                                    `arrive` from saidValueAt, and averages them, so it
//                                    blurs without the frame being drawn again
//   iChannel0, below(p)              what the layers below drew, which a layer's output replaces
//   backdrop(p), iHasBackdrop        the picture under the title, the footage in Final Cut
//                                    Pro and a sample picture in previews, premultiplied
//                                    linear, clamped at its edges; whether there is one.
//                                    The layers draw over nothing and what they leave is
//                                    laid over it, so a layer samples it, to bend or
//                                    blur it, rather than passing it on
//   textMasks(p)                     coverage of all glyphs, accented ones, the said word and
//                                    the word before, each at its word's opacity
//   textWord(p), iWordCount          the index of the word covering p, its smoothed edge
//                                    included, -1 between words, and how many words there are
//   claimWord(word, coverage)        says the pixel shows word `word`'s content, where it
//                                    covers any of it, for content drawn apart from
//                                    the word's glyphs, as an extrusion is: the smear
//                                    then moves it with that word rather than with the
//                                    word whose glyph is nearest. The topmost claim holds
//   wordValue(uControl, word), wordValueAt(uControl, word, share)
//   saidValue(uControl), saidValueAt(uControl, share)
//                                    a control's value at a word, or at the said word,
//                                    now or `share` of the way through the exposure: each
//                                    word plays the layer's Word by Word tracks from when
//                                    it is said, or, with none, its in tracks while words
//                                    come on as they are said, which the control's
//                                    uniform then leaves out (TextLayerMotion.h); the
//                                    uniform's value otherwise, at an int or switch, and
//                                    at word -1
//   random(p), noise(p)              a hash and smooth value noise, 0 to 1, for effects
//                                    that vary by word, place or time
//   textDistance(p)                  how far p is from the glyphs' edge, negative inside them
//                                    and down to half an em in: a signed distance, smooth
//                                    across the edge, whose slope faces out of the letter
//   textNearOpacity(p), accentDistance(p)
//   saidDistance(p), saidNearOpacity(p), previousDistance(p), previousNearOpacity(p)
//                                    how far p is from those shapes (0 inside, far past 2
//                                    ems), and the opacity of the nearest part
//   strokeDistance(p), strokeProgress(p), strokeDirection(p)
//                                    exactly how far p is from the pen strokes of the
//                                    text, in any font (TextGlyphStrokes.h), how far along all
//                                    of them, 0 to 1 in reading order, the nearest
//                                    point lies, and which way it runs, in radians from
//                                    0 (level) to just under pi, y up
//   strokeWrittenDistance(p, upTo)   how far p is from the strokes written up to upTo
//                                    of their length, ending in a round pen tip
//   strokeRadius(p)                  half the letter's thickness at the nearest stroke
//   strokeWritten(p, upTo)           0 to 1, how much of p the pen has written by upTo:
//                                    each pixel of the letter, and what is drawn around
//                                    it, once the pen passes its stroke, with a round tip
//   wholeRest(p), saidRest(p)        p moved back to where the text or the said word rests
//   over(top, under), premultiplied(c), edge(d), boxDistance(p, box, radius), grow(box, by)
@interface TextShaderHost : NSObject
+ (SSHost *)host;
@end

// The host's lanes, ahead of a shader's own.
enum { TextHostLaneCount = 41, TextHostLineLimit = 16 };

// Where one render's pixels and inputs sit in frame space.
typedef struct {
  CGSize frame;
  // Frame pixels per output pixel, and the frame position of the output's
  // first pixel's corner.
  CGSize pixel;
  CGPoint outputOrigin;
  CGSize outputPixels;
  // The rect the glyph inputs and their distance fields cover, in their own
  // space (TextScene's inputsToFrame), and their size in pixels.
  CGRect inputFrame;
  CGSize inputPixels;
  // The rect the distance fields cover in the same space, and how many glyph
  // pixels each of theirs spans each way.
  CGRect fieldFrame;
  CGFloat fieldFactor;
  // The frame rect the picture under the title covers, CGRectNull without one.
  CGRect backdropFrame;
} TextRenderPlacement;

// Fills the host's lanes for `scene` drawn as `placement` says.
void TextFillHostLanes(simd_float4 *lanes, TextScene *scene, TextRenderPlacement placement);

// A straight-alpha sRGB colour in linear light, decoded with the sRGB curve,
// alpha kept.
simd_float4 TextLinearColour(simd_float4 colour);

NS_ASSUME_NONNULL_END
