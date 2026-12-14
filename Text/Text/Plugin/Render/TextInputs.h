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
// sits in the inputs' space, which the scene's inputsToFrame shows in the
// frame, for the shaders to find it.
@interface TextInputs : NSObject
@property(nonatomic, readonly) id<MTLTexture> shape, opacity, words, textField, saidField;
// Which piece each pixel moves with for the smear: its character while the
// scene's characters move and number no more than TextOwnedCharacterLimit,
// numbered as `words` is, else its word, `words` itself.
@property(nonatomic, readonly) id<MTLTexture> owners;
// Whether `owners` numbers characters.
@property(nonatomic, readonly) BOOL ownersAreCharacters;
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
// The distance fields cover more than the glyphs, at a whole `fieldFactor`
// fewer pixels each way for big type: `fieldFrame` in the inputs' space,
// `fieldWidth` by `fieldHeight` pixels, the first starting `fieldOrigin`
// pixels from the glyph textures' first, each spanning fieldFactor by
// fieldFactor of theirs.
@property(nonatomic, readonly) CGRect fieldFrame;
@property(nonatomic, readonly) NSUInteger fieldFactor, fieldWidth, fieldHeight;
@property(nonatomic, readonly) simd_int2 fieldOrigin;
// Which word each pixel follows when the text's motion is smeared
// (TextMotionBlur.h): measured once for these inputs and kept with them, nil
// until a smeared frame has. `keepable` says whether the inputs will be kept
// for later frames, so measuring is worth keeping too.
@property(atomic, readonly, nullable) id<MTLTexture> ownerField;
@property(nonatomic, readonly) BOOL keepable;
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
// The most characters the smear tells apart, as their numbers are bytes.
static const NSUInteger TextOwnedCharacterLimit = 254;

// Encodes the glyphs' shape, opacity and owners' numbers as the distance
// fields see them, at their resolution over their frame, for those of
// `coverage`, `values` and `owners` given: the glyph textures themselves when the two
// match, else reduced into scratch textures for `commands` or, without
// `scratch`, textures of their own.
BOOL TextInputsEncodeFieldCoverage(TextInputs *inputs, RSMetal *metal, id<MTLCommandBuffer> commands, BOOL scratch,
                                   id<MTLTexture> _Nullable *_Nullable coverage, id<MTLTexture> _Nullable *_Nullable values,
                                   id<MTLTexture> _Nullable *_Nullable owners);
// Keeps `owners`, measured for `inputs` by commands that have completed, with
// them.
void TextInputsKeepOwners(TextInputs *inputs, id<MTLTexture> owners);

// Notes that a frame was drawn on `metal`. Once nothing has been drawn for a
// few seconds, the kept inputs and `metal`'s scratch textures are let go, so
// a title sitting idle in a project costs no memory beyond its own.
void TextInputsNoteRender(RSMetal *metal);
// Lets go of every kept input now.
void TextInputsRelease(void);

NS_ASSUME_NONNULL_END
