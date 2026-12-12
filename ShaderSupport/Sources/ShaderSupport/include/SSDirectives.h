/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>
#import <simd/simd.h>

NS_ASSUME_NONNULL_BEGIN

// The controls a shader declares, each a directive comment above the uniform
// it feeds, in Mirage's syntax:
//
//   // #float label="Amount" min=0 max=2 default=0.5
//   uniform float uAmount;
//
// Kinds: #float, #int and #bool (a float, int or bool uniform), #color (vec3
// or vec4, default "#rrggbb" or "#rrggbbaa") and #point (vec2, default
// "x,y"). Only blank lines may separate a directive from its uniform. Other
// `// #word` comments are left alone.
typedef NS_ENUM(NSInteger, SSParameterKind) {
  SSParameterFloat,
  SSParameterInt,
  SSParameterBool,
  SSParameterColor,
  SSParameterPoint,
};

@interface SSParameter : NSObject
@property(nonatomic, readonly) SSParameterKind kind;
// The uniform's name, which identifies the control; `label` is what a panel
// shows, the name itself when the directive gives none.
@property(nonatomic, readonly, copy) NSString *name;
@property(nonatomic, readonly, copy) NSString *label;
// A number's range; 0 and 1 unless given.
@property(nonatomic, readonly) float minimum, maximum;
// As the shader receives it: a number or switch in x (1 for on), a colour as
// straight-alpha RGBA, a point in xy.
@property(nonatomic, readonly) simd_float4 defaultValue;
// Every attribute as written, for a host's own (`osc`, `space=box`).
@property(nonatomic, readonly, copy) NSDictionary<NSString *, NSString *> *attributes;
// The uniform's line, from 1, and its GLSL type, which decides how the
// shader reads the value: a number as a float, int or bool, a colour as a
// vec3 or vec4.
@property(nonatomic, readonly) NSUInteger line;
@property(nonatomic, readonly, copy) NSString *type;
// `value` kept to what the control allows: a number within its range, whole
// for an int, a switch 0 or 1.
- (simd_float4)valueClamped:(simd_float4)value;
@end

// A problem with the source, on a line from 1, or 0 for the whole shader.
@interface SSDiagnostic : NSObject
- (instancetype)initWithLine:(NSUInteger)line message:(NSString *)message;
@property(nonatomic, readonly) NSUInteger line;
@property(nonatomic, readonly, copy) NSString *message;
@end

@interface SSDirectives : NSObject
+ (instancetype)directivesInSource:(NSString *)source;
@property(nonatomic, readonly, copy) NSArray<SSParameter *> *parameters;
@property(nonatomic, readonly, copy) NSArray<SSDiagnostic *> *errors;
// The source with each declared uniform's line blanked, so the wrapper can
// feed it from its block while every other line keeps its number.
@property(nonatomic, readonly, copy) NSString *strippedSource;
@end

// The most controls one shader declares.
static const NSUInteger SSParameterLimit = 64;

NS_ASSUME_NONNULL_END
