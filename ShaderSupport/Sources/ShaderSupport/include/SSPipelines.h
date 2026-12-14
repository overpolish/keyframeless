/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>
#import <simd/simd.h>

#import "SSTranspiler.h"

NS_ASSUME_NONNULL_BEGIN

// Render pipelines for transpiled shaders on one GPU, compiled once per
// Metal source and pixel formats and kept for the most recent ones.
@interface SSPipelines : NSObject
- (instancetype)initWithDevice:(id<MTLDevice>)device;
@property(nonatomic, readonly) id<MTLDevice> device;
// Nil, with `error` saying why, for a shader that did not transpile or that
// Metal rejects. `formats` are the color attachments' pixel formats, the
// colour's first and then one for each of the host's outputs. Fragments
// replace what the colour target holds; each output is blended over its
// target by its alpha.
- (nullable id<MTLRenderPipelineState>)pipelineForShader:(SSShader *)shader
                                                 formats:(NSArray<NSNumber *> *)formats
                                                   error:(NSString *_Nullable *_Nullable)error;
@end

// Draws `shader` over the whole of the encoder's target: binds its block,
// `lanes` holding `shader.uniformCount` vec4s, and each texture it samples by
// name, all with `sampler`.
FOUNDATION_EXPORT void SSEncodeShader(id<MTLRenderCommandEncoder> encoder, id<MTLRenderPipelineState> pipeline, SSShader *shader,
                    const simd_float4 *lanes, NSDictionary<NSString *, id<MTLTexture>> *textures,
                    id<MTLSamplerState> sampler);

NS_ASSUME_NONNULL_END
