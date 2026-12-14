/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

#import "SSDirectives.h"

NS_ASSUME_NONNULL_BEGIN

// What a host supplies around every shader it runs. A shader is a
// Shadertoy-style `void mainImage(out vec4 fragColor, in vec2 fragCoord)`.
// The wrapper gives it one uniform block of vec4s: the host's
// `uniformCount` first, then one per declared control. `declarations` is GLSL
// the shader sees before its own code, typically defines naming the host's
// lanes (`#define iTime ssHost[0].w`) and helper functions. `textures` are
// sampler2D names the host binds. `fragCoord` is the GLSL expression
// mainImage receives as its coordinate, written in terms of gl_FragCoord.
// `controlDeclarations` is GLSL by control kind (an SSParameterKind number)
// added once for each control of that kind after `declarations`, with
// `$name` replaced by the control's uniform name and `$index` by its place
// among the shader's controls, from 0: a host's own forms of a control, such
// as its value somewhere else. `outputs` names vec4s the shader may write
// besides its colour, through the host's helpers, to color attachments 1
// onwards: each starts at 0 and is blended over what its target holds by
// its alpha (SSPipelines.h), so a shader that leaves one alone changes
// nothing there.
@interface SSHost : NSObject
- (instancetype)initWithUniformCount:(NSUInteger)uniformCount
                        declarations:(NSString *)declarations
                 controlDeclarations:(NSDictionary<NSNumber *, NSString *> *)controlDeclarations
                            textures:(NSArray<NSString *> *)textures
                             outputs:(NSArray<NSString *> *)outputs
                           fragCoord:(NSString *)fragCoord;
@property(nonatomic, readonly) NSUInteger uniformCount;
@property(nonatomic, readonly, copy) NSString *declarations;
@property(nonatomic, readonly, copy) NSDictionary<NSNumber *, NSString *> *controlDeclarations;
@property(nonatomic, readonly, copy) NSArray<NSString *> *textures;
@property(nonatomic, readonly, copy) NSArray<NSString *> *outputs;
@property(nonatomic, readonly, copy) NSString *fragCoord;
@end

// A shader turned into Metal, or the reason it could not be.
@interface SSShader : NSObject
// The complete Metal source, a full-screen vertex function included; nil on
// failure.
@property(nonatomic, readonly, copy, nullable) NSString *msl;
// A hash of the Metal source, for keying pipelines.
@property(nonatomic, readonly, copy, nullable) NSString *digest;
@property(nonatomic, readonly, copy) NSString *vertexName, *fragmentName;
@property(nonatomic, readonly, copy) NSArray<SSParameter *> *parameters;
// The first problem, on a line of the shader's own source from 1, or 0 when
// it lies outside it. Nil when the shader compiled.
@property(nonatomic, readonly, nullable) SSDiagnostic *error;
// The block's length in vec4s: the host's lanes then the controls'.
@property(nonatomic, readonly) NSUInteger uniformCount;
// Where the block and each texture bind, or NSNotFound for a texture the
// shader never samples, which must then be left unbound.
@property(nonatomic, readonly) NSUInteger bufferIndex;
- (NSUInteger)textureIndexForName:(NSString *)name;
- (NSUInteger)samplerIndexForName:(NSString *)name;
@end

// `source` wrapped for `host` and compiled through glslang (GLSL to SPIR-V)
// and SPIRV-Cross (SPIR-V to Metal). Results are kept for the most recent
// sources, so asking again for a shader being edited is cheap.
FOUNDATION_EXPORT SSShader *SSTranspile(NSString *source, SSHost *host);

NS_ASSUME_NONNULL_END
