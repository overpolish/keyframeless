/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>

#import "TextSpeech.h"
#import "TextState.h"

NS_ASSUME_NONNULL_BEGIN

// Which words a glyph drawing takes: every one, the word being said, or the
// word said before it.
typedef NS_ENUM(NSInteger, TextWordPick) {
  TextWordPickAll,
  TextWordPickSaid,
  TextWordPickPrevious,
};

// How a mark gets to the said word: it is there already, with no word said
// before; it slides along the line from the word before; or it crosses over
// from the word before on another line, fading out there and in here.
typedef NS_ENUM(NSInteger, TextSaidPath) {
  TextSaidPathArrived,
  TextSaidPathSlides,
  TextSaidPathCrosses,
};

// The word being said and the one before, at rest in frame space, for the
// marks that follow it: their boxes, baselines and type sizes (they share a
// box when nothing was said before), how the mark gets from the one to the
// other, seconds since the said word was said, and the said word's pose: its
// transform and opacity. How a mark moves is its layer's Word by Word tracks'
// to decide (TextShaderHost.h).
typedef struct {
  BOOL said;
  CGRect from, to;
  CGFloat fromBaseline, toBaseline, fromEm, toEm;
  TextSaidPath path;
  double since;
  CGFloat opacity;
  CGAffineTransform transform;
} TextSaidGeometry;

// A title at one moment, laid out for a frame with every word in its pose:
// what the glyph inputs and the shaders' lanes are drawn from. Frame space as
// in TextLayout.h.
@interface TextScene : NSObject
// Nil when there is nothing to draw.
+ (nullable instancetype)sceneWithState:(TextState *)state frame:(CGSize)frame;
@property(nonatomic, readonly) TextState *state;
@property(nonatomic, readonly) TextLayout *layout;
// The type size in frame pixels, which the look's lengths are measured in.
@property(nonatomic, readonly) CGFloat em;
// The whole text's pose as a transform of frame space, and its opacity.
@property(nonatomic, readonly) CGAffineTransform wholeTransform;
@property(nonatomic, readonly) CGFloat wholeOpacity;
// How strongly the hold phase plays at this moment (TextHoldWeight), which
// the layers' hold waves follow too.
@property(nonatomic, readonly) CGFloat holdWeight;
// How the glyph inputs are drawn. Through the whole text's pose, or at rest,
// with no pose, when the pose only moves, turns and evenly scales the text a
// little: the shaders then read the inputs through the pose, so a whole-text
// move draws and measures one set of inputs for all its frames. Inputs drawn
// at rest leave out the whole text's opacity too, which the shaders apply;
// `inputOpacity` is what is drawn into them, 1 at rest.
@property(nonatomic, readonly) CGAffineTransform inputTransform;
@property(nonatomic, readonly) CGFloat inputOpacity;
// Where a point of the inputs shows in the frame: the whole text's pose for
// inputs drawn at rest, else none.
@property(nonatomic, readonly) CGAffineTransform inputsToFrame;
// Where the glyphs land in the inputs, in frame space through inputTransform:
// each word's box moved as it is, for every word that shows. Null when none
// does.
@property(nonatomic, readonly) CGRect inputGlyphBounds;
// Whether each word comes on as it is said, playing the Word by Word or in
// phase itself, and how far into what it plays as it is said word `index`
// is, now or `seconds` before: the time since it was said, long on a still
// and negative before, sped up so a word finishes by the time the next is
// said where that comes sooner than its animation's length.
@property(nonatomic, readonly) BOOL revealsWords;
- (double)sinceSaidOfWord:(NSUInteger)index;
- (double)sinceSaidOfWord:(NSUInteger)index before:(double)seconds;
// The word being said, its index in the layout's words, and how long ago.
@property(nonatomic, readonly) TextSaid said;
// Whether every word, and character, shows at full opacity, so what shows of
// the glyphs is their whole shape.
@property(nonatomic, readonly) BOOL wordsShowWhole;
// Word `index`'s pose as a transform of frame space; none for NSNotFound.
- (CGAffineTransform)transformOfWord:(NSUInteger)index;
// The characters while the motion moves them, each in its own pose on top of
// its word's; nil when only words move.
@property(nonatomic, readonly, nullable) NSArray<TextCharacter *> *characters;
// Character `character`'s pose, its word's included, as a transform of frame
// space; word `word`'s while only words move.
- (CGAffineTransform)transformOfCharacter:(NSUInteger)character word:(NSUInteger)word;
// Draws the `which` glyphs of the `pick` words into `context`, whose
// transform maps frame space to its pixels, in its current text drawing mode:
// each word in its pose and at its opacity, or with `shape` at full strength,
// as the outline of what shows, so a word that is not showing is left out.
- (void)drawGlyphs:(TextGlyphs)which words:(TextWordPick)pick shape:(BOOL)shape inContext:(CGContextRef)context;
// Draws word `index`'s glyphs alone at full strength, in its pose, if it
// shows; and the same for character `index` while characters move.
- (void)drawGlyphsOfWord:(NSUInteger)index inContext:(CGContextRef)context;
- (void)drawGlyphsOfCharacter:(NSUInteger)index inContext:(CGContextRef)context;
// Everything the glyph inputs depend on from the scene: the text and its
// markup, style, placement and look, every word's and character's pose and
// the word being said; the frame and the region drawn are the caller's to add. Equal keys draw equal inputs, so frames that hold still
// can share them (TextInputs.h); the moment within a pose does not count.
@property(nonatomic, readonly) NSData *inputKey;
@end

@interface TextScene (Said)
@property(nonatomic, readonly) TextSaidGeometry saidGeometry;
@end

NS_ASSUME_NONNULL_END
