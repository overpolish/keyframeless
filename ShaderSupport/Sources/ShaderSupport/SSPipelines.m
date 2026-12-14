/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "SSPipelines.h"

// Edited shaders leave pipelines behind, so only this many are kept.
static const NSUInteger SSPipelineLimit = 64;

@implementation SSPipelines {
  NSMutableDictionary<NSString *, id<MTLRenderPipelineState>> *_pipelines;
  NSMutableOrderedSet<NSString *> *_recency;
}

- (instancetype)initWithDevice:(id<MTLDevice>)device {
  if ((self = [super init])) {
    _device = device;
    _pipelines = [NSMutableDictionary dictionary];
    _recency = [NSMutableOrderedSet orderedSet];
  }
  return self;
}

- (id<MTLRenderPipelineState>)pipelineForShader:(SSShader *)shader formats:(NSArray<NSNumber *> *)formats error:(NSString **)error {
  if (!shader.msl) {
    if (error) *error = shader.error.message ?: @"The shader did not compile.";
    return nil;
  }
  NSString *key = [NSString stringWithFormat:@"%@ %@", shader.digest, [formats componentsJoinedByString:@","]];
  @synchronized(self) {
    id<MTLRenderPipelineState> pipeline = _pipelines[key];
    if (pipeline) {
      [_recency removeObject:key];
      [_recency addObject:key];
      return pipeline;
    }
  }
  NSError *problem = nil;
  id<MTLLibrary> library = [_device newLibraryWithSource:shader.msl options:nil error:&problem];
  id<MTLFunction> vertex = [library newFunctionWithName:shader.vertexName];
  id<MTLFunction> fragment = [library newFunctionWithName:shader.fragmentName];
  id<MTLRenderPipelineState> pipeline = nil;
  if (vertex && fragment) {
    MTLRenderPipelineDescriptor *descriptor = [[MTLRenderPipelineDescriptor alloc] init];
    descriptor.vertexFunction = vertex;
    descriptor.fragmentFunction = fragment;
    [formats enumerateObjectsUsingBlock:^(NSNumber *format, NSUInteger i, BOOL *__unused stop) {
      MTLRenderPipelineColorAttachmentDescriptor *attachment = descriptor.colorAttachments[i];
      attachment.pixelFormat = (MTLPixelFormat)format.unsignedIntegerValue;
      if (!i) return;
      attachment.blendingEnabled = YES;
      attachment.sourceRGBBlendFactor = attachment.sourceAlphaBlendFactor = MTLBlendFactorSourceAlpha;
      attachment.destinationRGBBlendFactor = attachment.destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
    }];
    pipeline = [_device newRenderPipelineStateWithDescriptor:descriptor error:&problem];
  }
  if (!pipeline) {
    if (error) *error = problem.localizedDescription ?: @"Metal could not compile the shader.";
    return nil;
  }
  @synchronized(self) {
    _pipelines[key] = pipeline;
    [_recency addObject:key];
    while (_recency.count > SSPipelineLimit) {
      [_pipelines removeObjectForKey:_recency.firstObject];
      [_recency removeObjectAtIndex:0];
    }
  }
  return pipeline;
}

@end

void SSEncodeShader(id<MTLRenderCommandEncoder> encoder, id<MTLRenderPipelineState> pipeline, SSShader *shader,
                    const simd_float4 *lanes, NSDictionary<NSString *, id<MTLTexture>> *textures,
                    id<MTLSamplerState> sampler) {
  [encoder setRenderPipelineState:pipeline];
  if (shader.bufferIndex != NSNotFound)
    [encoder setFragmentBytes:lanes length:shader.uniformCount * sizeof(simd_float4) atIndex:shader.bufferIndex];
  [textures enumerateKeysAndObjectsUsingBlock:^(NSString *name, id<MTLTexture> texture, BOOL *__unused stop) {
    NSUInteger textureIndex = [shader textureIndexForName:name], samplerIndex = [shader samplerIndexForName:name];
    if (textureIndex != NSNotFound) [encoder setFragmentTexture:texture atIndex:textureIndex];
    if (samplerIndex != NSNotFound) [encoder setFragmentSamplerState:sampler atIndex:samplerIndex];
  }];
  [encoder drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
}
