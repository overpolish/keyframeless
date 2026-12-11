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

// One word of a line: its characters in the text, and its box in frame space
// from the start of its first glyph to the end of its last, line high.
@interface TextWord : NSObject
@property(nonatomic, readonly) NSRange range;
@property(nonatomic, readonly) CGRect bounds;
@end

// One laid-out line: its characters, its baseline's start in frame space, its
// typographic box (ascent to descent, start to end of its glyphs), and words.
@interface TextLine : NSObject
@property(nonatomic, readonly) NSRange range;
@property(nonatomic, readonly) CGPoint baseline;
@property(nonatomic, readonly) CGRect bounds;
@property(nonatomic, readonly, copy) NSArray<TextWord *> *words;
@end

// The text laid out for a frame: its box and its lines, and drawing from them.
@interface TextLayout : NSObject
// Nil for empty text, a degenerate frame or a type size of 0.
+ (nullable instancetype)layoutWithText:(NSString *)text
                                  style:(TextStyle *)style
                                  frame:(CGSize)frame
                              placement:(TextPlacement)placement;
// As wide as `placement.width`, or as the longest line when that is 0, and as
// tall as the lines, placed by the anchor.
@property(nonatomic, readonly) CGRect box;
// The box grown by enough for glyphs that overhang their typographic bounds,
// for anti-aliasing, and for tracking past the last glyph.
@property(nonatomic, readonly) CGRect drawBounds;
@property(nonatomic, readonly, copy) NSArray<TextLine *> *lines;
// Draws every line into `context`, whose current transform maps frame space
// to the context's pixels.
- (void)drawInContext:(CGContextRef)context;
@end

NS_ASSUME_NONNULL_END
