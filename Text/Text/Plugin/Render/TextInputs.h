/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>

@import RenderSupport;

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

// The glyph inputs every layer reads, on the GPU: the glyphs' shape, their
// opacity and which word covers each pixel (TextRaster.h), and the distance
// fields measured from them, for the region of a frame where the glyphs land
// and as far around them as shapes are measured. `frame` is where that region
// sits in frame space, for the shaders to find it.
@interface TextInputs : NSObject
@property(nonatomic, readonly) id<MTLTexture> shape, opacity, words, textField, saidField;
// How far inside the glyphs each pixel is from their edge, in red, measured
// with textField, so the two make a signed distance.
@property(nonatomic, readonly) id<MTLTexture> insideField;
// How far each pixel is from the text's pen strokes, in x and z, and the
// numbers of the nearest segments, earliest and latest where strokes cross,
// counting from 1 in 65535ths, in y and w (TextStrokes.h); the segments,
// 1024 to a row, two texels each; and where along the strokes the pen
// writes each pixel they cover, with how fast that changes, or -1.
@property(nonatomic, readonly) id<MTLTexture> strokeField, strokeSegments, strokeOwner;
@property(nonatomic, readonly) CGRect frame;
@end

// The inputs for `scene` drawn as `image`, kept to within reach of `tile`.
// Glyphs that hold still from frame to frame, as most of a clip does, draw the
// same inputs, so those are kept and handed back again instead of being drawn
// and measured anew: the moment a scene shows within a pose does not change
// them (TextScene's inputKey). New inputs are drawn on the CPU and their
// distance fields encoded into `commands`; `fresh` says so, and once
// `commands` has completed TextInputsKeep makes them available to later
// frames, so no frame reads a field the GPU has not finished. Only inputs
// asked for a second time are kept, so frames of moving words, each drawn
// once, do not push out those holding still. The kept ones
// stay within a memory budget, the least used going first. Nil when the GPU
// cannot make room.
//
// Only the distance fields some layer reads are measured, `measureText` for
// the glyphs', `measureSaid` for the said word's and `measureStrokes` for the
// pen strokes'; one not measured is a single empty pixel.
TextInputs *_Nullable TextInputsFor(TextScene *_Nullable scene, CGSize frame, CGRect image, CGRect tile,
                                    RSMetal *metal, id<MTLCommandBuffer> commands, BOOL measureText,
                                    BOOL measureSaid, BOOL measureStrokes, BOOL *fresh);
void TextInputsKeep(TextInputs *inputs);

// Notes that a frame was drawn on `metal`. Once nothing has been drawn for a
// few seconds, the kept inputs and `metal`'s scratch textures are let go, so
// a title sitting idle in a project costs no memory beyond its own.
void TextInputsNoteRender(RSMetal *metal);
// Lets go of every kept input now.
void TextInputsRelease(void);

NS_ASSUME_NONNULL_END
