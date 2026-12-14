/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>
#import <Foundation/Foundation.h>

#import "TextStyle.h"

NS_ASSUME_NONNULL_BEGIN

// Where the text sits, decided once so the render and the on-screen control
// agree. Frame space is the frame's own pixels at full resolution: origin at
// its bottom-left corner, y up.

// How lines line up in the box, and which side of the box Position holds.
typedef NS_ENUM(NSInteger, TextAlignment) {
  TextAlignmentLeft = 0,
  TextAlignmentCentre = 1,
  TextAlignmentRight = 2,
};

// Which edge of the box Position holds vertically. Captions use the bottom,
// so the last line stays put as lines are added above it.
typedef NS_ENUM(NSInteger, TextAnchor) {
  TextAnchorTop = 0,
  TextAnchorMiddle = 1,
  TextAnchorBottom = 2,
};

// `position` is the box's anchor point as a fraction of the frame from its
// bottom-left corner, the convention of FxPlug point parameters: the left,
// centre or right of the box by `alignment`, and its top, middle or bottom by
// `anchor`. `width` is the box's width in frame pixels, which lines wrap to;
// 0 fits the box to the longest line and wraps only at the frame's width.
typedef struct {
  CGPoint position;
  CGFloat width;
  TextAlignment alignment;
  TextAnchor anchor;
} TextPlacement;

// A centred placement with the middle anchored, as Text's defaults are.
static inline TextPlacement TextPlacementMake(CGPoint position, CGFloat width) {
  return (TextPlacement){position, width, TextAlignmentCentre, TextAnchorMiddle};
}

// The anchor's place on a box, as fractions of its width and height.
static inline CGPoint TextAnchorUnit(TextPlacement placement) {
  return CGPointMake((CGFloat)placement.alignment * 0.5, (CGFloat)(TextAnchorBottom - placement.anchor) * 0.5);
}

// One word of a line: its characters in the text with the punctuation beside
// it, and its box in frame space from the start of its first glyph to the end
// of its last, as high as its line's letters reach.
@interface TextWord : NSObject
@property(nonatomic, readonly) NSRange range;
@property(nonatomic, readonly) CGRect bounds;
@end

// One character of a word as a reader sees it, a letter with its accents or
// an emoji, or a ligature's letters together: its characters in the text, its
// box in frame space from its glyph's start to its advance, as high as its
// line's letters reach, and the word it belongs to, indexed like `words`.
@interface TextCharacter : NSObject
@property(nonatomic, readonly) NSRange range;
@property(nonatomic, readonly) CGRect bounds;
@property(nonatomic, readonly) NSUInteger word;
@end

// One laid-out line: its characters, its baseline's start in frame space, its
// box, and words. The box runs from the start to the end of its glyphs and
// from cap height to the baseline, out to the glyphs where descenders or
// accents pass those, so capitals sit centred in it in any font. The
// typographic box runs from ascent to descent, the room a caret takes.
// `insertionEnd` is the last place a caret can stand on it: before the line
// break or wrapping space that ends it, if any.
@interface TextLine : NSObject
@property(nonatomic, readonly) NSRange range;
@property(nonatomic, readonly) CGPoint baseline;
@property(nonatomic, readonly) CGRect bounds;
@property(nonatomic, readonly) CGRect typographicBounds;
@property(nonatomic, readonly, copy) NSArray<TextWord *> *words;
@property(nonatomic, readonly) NSUInteger insertionEnd;
// The frame x of a caret before the character at `index`.
- (CGFloat)offsetForIndex:(NSUInteger)index;
// The insertion point on this line nearest frame x `x`.
- (NSUInteger)indexAtX:(CGFloat)x;
@end

// Words set apart from the rest: their ranges in the text, and the face and
// multiple of the type size they take.
@interface TextAccentSpans : NSObject
- (instancetype)initWithRanges:(NSArray<NSValue *> *)ranges fontName:(NSString *)fontName scale:(CGFloat)scale;
@property(nonatomic, readonly, copy) NSArray<NSValue *> *ranges;
@property(nonatomic, readonly, copy) NSString *fontName;
@property(nonatomic, readonly) CGFloat scale;
@end

// The text laid out for a frame: its box and its lines, and drawing from them.
@interface TextLayout : NSObject
// Nil for empty text, a degenerate frame or a type size of 0.
+ (nullable instancetype)layoutWithText:(NSString *)text
                                  style:(TextStyle *)style
                                  frame:(CGSize)frame
                              placement:(TextPlacement)placement;
// The same with `accents` set in their own face and size, and each line
// starting `step` ems further along than the one before, a staircase. The box
// grows to hold the steps and keeps its anchor where Position puts it.
+ (nullable instancetype)layoutWithText:(NSString *)text
                                  style:(TextStyle *)style
                                  frame:(CGSize)frame
                              placement:(TextPlacement)placement
                                accents:(nullable TextAccentSpans *)accents
                                   step:(CGFloat)step;
// Whether the character at `index` is in an accent span.
- (BOOL)isAccentedAtIndex:(NSUInteger)index;
// As wide as `placement.width`, or as the longest line when that is 0, and as
// tall as the lines' letters reach, placed by the anchor.
@property(nonatomic, readonly) CGRect box;
// The box grown by enough for glyphs that overhang their typographic bounds,
// for anti-aliasing, and for tracking past the last glyph.
@property(nonatomic, readonly) CGRect drawBounds;
@property(nonatomic, readonly, copy) NSArray<TextLine *> *lines;
// Draws every line into `context`, whose current transform maps frame space
// to the context's pixels.
- (void)drawInContext:(CGContextRef)context;
@end

// Drawing word by word, or character by character, so each can move on its
// own.
@interface TextLayout (Glyphs)
// Every word of every line, in reading order.
@property(nonatomic, readonly, copy) NSArray<TextWord *> *words;
// Every character of every word, in reading order; the spaces between words
// are none.
@property(nonatomic, readonly, copy) NSArray<TextCharacter *> *characters;
// Which glyphs a drawing takes: all, or only those in or out of the
// accent spans, so accented words can take a colour of their own.
typedef NS_ENUM(NSInteger, TextGlyphs) {
  TextGlyphsAll,
  TextGlyphsAccented,
  TextGlyphsPlain,
};

// Draws `which` glyphs into `context` in its current text drawing mode, each
// word's with `transforms[i]` applied in frame space and at `alphas[i]`, both
// indexed like `words`; glyphs between words draw at `alpha` unmoved. With no transforms every glyph draws unmoved at
// `alpha`. Glyphs at no opacity are skipped.
- (void)drawGlyphs:(TextGlyphs)which
         inContext:(CGContextRef)context
        transforms:(const CGAffineTransform *_Nullable)transforms
            alphas:(const CGFloat *_Nullable)alphas
             alpha:(CGFloat)alpha;
// The same with each character's glyphs moved by `transforms[i]` and drawn at
// `alphas[i]`, indexed like `characters`, which are this layout's.
- (void)drawGlyphs:(TextGlyphs)which
         inContext:(CGContextRef)context
        characters:(NSArray<TextCharacter *> *)characters
        transforms:(const CGAffineTransform *)transforms
            alphas:(const CGFloat *)alphas
             alpha:(CGFloat)alpha;
// Calls `block` for every glyph in reading order with the word and character
// it belongs to, indexed like `words` and `characters` and NSNotFound between
// words, the characters it shows, its font and glyph, and its baseline origin
// in frame space, unmoved.
- (void)enumerateGlyphsUsingBlock:(void (^)(NSUInteger word, NSUInteger character, NSString *characters, CTFontRef font,
                                            CGGlyph glyph, CGPoint origin))block;
@end

// Caret and selection geometry for editing in place. Insertion points run
// from 0 to the text's length. Text that ends in a line break has an empty
// last line, which Core Text does not lay out, so these place it one line
// below the last.
@interface TextLayout (Editing)

// The insertion point nearest a frame point: on the nearest line by height,
// then the nearest along it.
- (NSUInteger)indexAtPoint:(CGPoint)point;
// A zero-wide rect at the caret before `index`, its line's height.
- (CGRect)caretRectForIndex:(NSUInteger)index;
// What `range` covers on each line it touches, line high, as CGRects. A
// selected line break shows as a short span past the line's end.
- (NSArray<NSValue *> *)selectionRectsForRange:(NSRange)range;
// The insertion point `lines` lines below `index`, or above when negative,
// nearest the caret's x; past the first or last line, the text's start or end.
- (NSUInteger)indexFromIndex:(NSUInteger)index movingLines:(NSInteger)lines;
// Where the caret stands when there is no text: at Position, one line high.
+ (CGRect)caretRectForEmptyTextWithStyle:(TextStyle *)style frame:(CGSize)frame placement:(TextPlacement)placement;
@end

NS_ASSUME_NONNULL_END
