/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

#import "TextMotion.h"
#import "TextStyle.h"

NS_ASSUME_NONNULL_BEGIN

// How a title looks beyond its font, colour and layout: the layers drawn
// around the type and how it moves. A clip keeps its look whole in one hidden
// parameter, so it renders the same wherever its template went. Lengths are
// in ems of the type, so a look scales with Size. Colours are straight-alpha
// sRGB.

// A line around each glyph, drawn behind the fill so only its outer half
// shows: `width` is what shows.
typedef struct {
  BOOL on;
  TextColour colour;
  CGFloat width;
} TextOutlineLook;

// The type's shadow, falling `distance` at `angle` degrees clockwise from
// straight up (180 falls straight down), its edge spread over `softness`.
typedef struct {
  BOOL on;
  TextColour colour;
  CGFloat angle, distance, softness;
} TextShadowLook;

// Light around the type, reaching `radius` past its edge and fading out.
typedef struct {
  BOOL on;
  TextColour colour;
  CGFloat radius;
} TextGlowLook;

typedef NS_ENUM(NSInteger, TextBackgroundShape) {
  // One box behind all the lines.
  TextBackgroundBlock,
  // A box behind each line, as captions are set.
  TextBackgroundLines,
};

// A box behind the text, `padding` past it on every side, with corners
// rounded by `radius`.
typedef struct {
  BOOL on;
  TextBackgroundShape shape;
  TextColour colour;
  CGFloat padding, radius;
} TextBackgroundLook;

@interface TextLook : NSObject
- (instancetype)initWithAllCaps:(BOOL)allCaps
                        outline:(TextOutlineLook)outline
                         shadow:(TextShadowLook)shadow
                           glow:(TextGlowLook)glow
                     background:(TextBackgroundLook)background
                         motion:(TextMotion *)motion NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
// Nothing but the type, standing still.
+ (instancetype)plain;
@property(nonatomic, readonly) BOOL allCaps;
@property(nonatomic, readonly) TextOutlineLook outline;
@property(nonatomic, readonly) TextShadowLook shadow;
@property(nonatomic, readonly) TextGlowLook glow;
@property(nonatomic, readonly) TextBackgroundLook background;
@property(nonatomic, readonly) TextMotion *motion;
// How far past the type's own bounds anything in the look reaches, in ems,
// so a render covers it.
@property(nonatomic, readonly) CGFloat reach;
@end

NS_ASSUME_NONNULL_END
