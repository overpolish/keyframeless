/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "SSTranspiler.h"

NS_ASSUME_NONNULL_BEGIN

@interface SSHost ()
// Everything the host adds, condensed, so cached shaders are told apart by
// what they were wrapped in.
@property(nonatomic, readonly, copy) NSString *identity;
@end

// The first 128 bits of a SHA-256 of `text`, in hex.
FOUNDATION_EXPORT NSString *SSDigest(NSString *text);

@interface SSShader ()
@property(nonatomic, copy, nullable) NSString *msl, *digest;
@property(nonatomic, copy) NSString *vertexName, *fragmentName;
@property(nonatomic, copy) NSArray<SSParameter *> *parameters;
@property(nonatomic, nullable) SSDiagnostic *error;
@property(nonatomic) NSUInteger uniformCount, bufferIndex;
- (void)setTextureIndex:(NSUInteger)texture sampler:(NSUInteger)sampler forName:(NSString *)name;
@end

// The full GLSL glslang compiles: the block, the host's textures, outputs and
// declarations, each control's declarations by kind, the shader's own source with its control uniforms fed from
// the block, and a main that calls mainImage. The shader's source starts at
// line 1, and everything the wrapper adds sits at line 1000000 or past it, so
// an error's line says whose it is.
FOUNDATION_EXPORT NSString *SSWrappedSource(SSDirectives *directives, SSHost *host);
static const NSUInteger SSWrapperLine = 1000000;

NS_ASSUME_NONNULL_END
