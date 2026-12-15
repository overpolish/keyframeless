/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>
#import <simd/simd.h>

@import ShaderSupport;

#import "TextLayerMotion.h"

NS_ASSUME_NONNULL_BEGIN

// One layer of a look's stack, drawn back to front: a GLSL shader that reads
// what the layers below drew and the text's glyphs and layout
// (TextShaderHost.h), and replaces it with its own picture. A layer names a
// bundled shader (TextShaderLibrary.h), or carries its own source once
// edited. Its values set the controls the shader declares, by uniform name;
// a control with no value takes the shader's default.
//
// In JSON: {"shader": "outline", "values": {"uWidth": 0.04, "uColor": "#000000"}},
// or {"source": "...", "values": {...}}, either with "motion" moving its
// controls (TextLayerMotion.h) and "expose" listing, by uniform name, the
// controls the clip's Style panel offers (TextExposure.h). A number or int is
// a number, a switch true or false, a colour a hex string, a point [x, y] in
// ems from the text box's centre.
@interface TextLayer : NSObject <NSCopying>
+ (instancetype)layerWithShader:(NSString *)identifier;
+ (instancetype)layerWithSource:(NSString *)source;
// Nil for an object that names neither a bundled shader nor a source.
+ (nullable instancetype)layerWithJSONObject:(nullable id)object;
// The bundled shader, nil once the layer carries its own source.
@property(nonatomic, readonly, copy, nullable) NSString *shader;
// The layer's GLSL: its own, or the bundled shader's.
@property(nonatomic, readonly, copy) NSString *source;
// Gives the layer its own source, leaving the bundled shader behind.
- (void)setOwnSource:(NSString *)source;
// The bundled shader's title, or "Shader" for one of the layer's own.
@property(nonatomic, readonly, copy) NSString *title;
// The controls its source declares; empty while the directives are broken.
@property(nonatomic, readonly, copy) NSArray<SSParameter *> *parameters;
// Whether its source says, with a `// #wholeframe` line, that it draws across
// the whole frame. Layers run only over the part of the frame within reach of
// the text, the padded box and the points layers declare, unless one says so.
@property(nonatomic, readonly) BOOL drawsWholeFrame;
// A control's value as the shader receives it (SSParameter.h): the stored one
// kept to what the control allows, or the default.
- (simd_float4)valueForParameter:(SSParameter *)parameter;
- (void)setValue:(simd_float4)value forParameter:(SSParameter *)parameter;
// The value of the control named `name`, or `fallback` when the source
// declares none.
- (simd_float4)valueNamed:(NSString *)name fallback:(simd_float4)fallback;
// How its controls move with the text; none by default.
@property(nonatomic) TextLayerMotion *motion;
// The uniform names of the controls a template offers in the Style panel, in
// no particular order; none by default.
@property(nonatomic, copy) NSArray<NSString *> *exposed;
// The SF Symbol its tab shows in the Style panel: the template's, as
// "symbol", or else its shader's (TextShaderLibrary symbolInSource:); nil for
// neither. Setting nil goes back to the shader's.
@property(nonatomic, copy, nullable) NSString *symbol;
@property(nonatomic, readonly) NSDictionary<NSString *, id> *JSONObject;
@end

NS_ASSUME_NONNULL_END
