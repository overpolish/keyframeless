/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>

#import "TextSpeech.h"
#import "TextState.h"

NS_ASSUME_NONNULL_BEGIN

// What one mask of a title records.
typedef NS_ENUM(NSInteger, TextPaintKind) {
  // The glyphs' fill.
  TextPaintFace,
  // An outline layer's stroke.
  TextPaintOutline,
  // Everything the type covers, face and the look's outline, grown by
  // `spread`: what a shadow or glow is cast from.
  TextPaintSilhouette,
  // A background layer's boxes.
  TextPaintBackground,
  // A pill layer's box behind the said word.
  TextPaintPill,
  // An underline layer's line under the said word.
  TextPaintUnderline,
};

// Which words a glyph paint takes, by the word being said: every word, all
// but the said one, the said one alone, or the said one at the strength its
// glow has come up to with the word before at what is left of its own.
typedef NS_ENUM(NSInteger, TextWordPick) {
  TextWordPickAll,
  TextWordPickUnsaid,
  TextWordPickSaid,
  TextWordPickSaidFading,
};

// One mask to paint, moved by `offset` in frame pixels, as a shadow falls. A
// face or silhouette paint takes only the `glyphs` and `words` it names, so
// accented words and the said word can be painted apart in their own colour.
typedef struct {
  TextPaintKind kind;
  CGFloat spread;
  CGPoint offset;
  TextGlyphs glyphs;
  TextWordPick words;
} TextPaint;

// A title at one moment, laid out for a frame with every word in its pose:
// what the render and the previews paint masks from. Frame space as in
// TextLayout.h.
@interface TextScene : NSObject
// Nil when there is nothing to draw.
+ (nullable instancetype)sceneWithState:(TextState *)state frame:(CGSize)frame;
@property(nonatomic, readonly) TextState *state;
@property(nonatomic, readonly) TextLayout *layout;
// The type size in frame pixels, which the look's lengths are measured in.
@property(nonatomic, readonly) CGFloat em;
// Whether anything is away from its resting pose, which a still frame's
// bounds do not cover.
@property(nonatomic, readonly) BOOL moving;
// Everything the scene can mark, in frame space; infinite while moving.
@property(nonatomic, readonly) CGRect bounds;
// The word being said, its index in the layout's words, and how long ago.
@property(nonatomic, readonly) TextSaid said;
// Paints into `context`, whose transform maps frame space to its pixels, in
// white at the coverage the paint records. Outlines and backgrounds take
// their sizes from `layer`.
- (void)paint:(TextPaint)paint layer:(nullable TextLayer *)layer inContext:(CGContextRef)context;
@end

NS_ASSUME_NONNULL_END
