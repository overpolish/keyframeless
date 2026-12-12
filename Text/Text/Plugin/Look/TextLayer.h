/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

#import "TextStyle.h"

NS_ASSUME_NONNULL_BEGIN

// One layer of a look's stack, drawn back to front. Each kind is a built-in
// function any template can add: the type's face, an outline around it, a
// shadow or glow cast from it, or a box behind it. Lengths are in ems of the
// type; colours are straight-alpha sRGB. Fields a kind does not use are kept
// but ignored, so switching a layer's kind keeps what it had.
typedef NS_ENUM(NSInteger, TextLayerKind) {
  // The glyphs' fill, in the clip's Color.
  TextLayerFace,
  // A line around each glyph, `width` of it showing outside the glyph: the
  // stroke straddles the edge and the face drawn over hides the inner half.
  TextLayerOutline,
  // The type's shadow, falling `distance` at `angle` degrees clockwise from
  // straight up (180 falls straight down), its edge spread over `softness`.
  TextLayerShadow,
  // Light around the type, reaching `radius` past its edge.
  TextLayerGlow,
  // A box `padding` past the text on every side with corners rounded by
  // `radius`: one behind the block, or one per line.
  TextLayerBackground,
};

typedef NS_ENUM(NSInteger, TextBackgroundShape) {
  TextBackgroundBlock,
  TextBackgroundLines,
};

@interface TextLayer : NSObject <NSCopying>
// A layer of `kind` with its defaults.
+ (instancetype)layerOfKind:(TextLayerKind)kind;
// Nil for an object that names no known kind.
+ (nullable instancetype)layerWithJSONObject:(nullable id)object;
@property(nonatomic) TextLayerKind kind;
@property(nonatomic) TextColour colour;
@property(nonatomic) CGFloat width;
@property(nonatomic) CGFloat angle, distance, softness;
@property(nonatomic) CGFloat radius;
@property(nonatomic) TextBackgroundShape shape;
@property(nonatomic) CGFloat padding;
// Only the fields its kind uses.
@property(nonatomic, readonly) NSDictionary<NSString *, id> *JSONObject;
// How far past the type's bounds the layer reaches, in ems, given the
// outline the stack casts shadows and glows from.
- (CGFloat)reachWithOutline:(CGFloat)outline;
@end

// The kinds' names in JSON and the Creator, indexed by kind.
NSArray<NSString *> *TextLayerKindNames(void);

NS_ASSUME_NONNULL_END
