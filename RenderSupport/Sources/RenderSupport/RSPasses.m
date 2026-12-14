/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "RSPasses.h"

// Matches RSDistanceUniforms in RenderSupport.metal.
typedef struct {
  simd_uint2 channels;
  float reach;
  uint32_t inverted;
} RSDistanceUniforms;

static void RSDispatch(id<MTLComputeCommandEncoder> encoder, id<MTLComputePipelineState> kernel, id<MTLTexture> grid) {
  NSUInteger width = kernel.threadExecutionWidth, height = MAX(kernel.maxTotalThreadsPerThreadgroup / width, (NSUInteger)1);
  [encoder setComputePipelineState:kernel];
  [encoder dispatchThreads:MTLSizeMake(grid.width, grid.height, 1) threadsPerThreadgroup:MTLSizeMake(width, height, 1)];
}

static BOOL RSEncodeField(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> coverage, id<MTLTexture> values,
                          simd_uint2 channels, float reach, BOOL inverted, id<MTLTexture> field) {
  id<MTLComputePipelineState> seed = [metal computePipelineWithFunction:@"RSJumpFloodSeed"];
  id<MTLComputePipelineState> step = [metal computePipelineWithFunction:@"RSJumpFloodStep"];
  id<MTLComputePipelineState> measure = [metal computePipelineWithFunction:@"RSJumpFloodDistance"];
  id<MTLTexture> seeds = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Uint
                                                   width:coverage.width
                                                  height:coverage.height
                                             forCommands:commands];
  id<MTLTexture> other = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Uint
                                                   width:coverage.width
                                                  height:coverage.height
                                             forCommands:commands];
  if (!seed || !step || !measure || !seeds || !other || channels.x > 3 || channels.y > 3) return NO;
  RSDistanceUniforms uniforms = {channels, MAX(reach, 1.0f), inverted ? 1u : 0u};
  id<MTLComputeCommandEncoder> encoder = [commands computeCommandEncoder];
  encoder.label = @"Distance Field";
  [encoder setTexture:coverage atIndex:0];
  [encoder setTexture:seeds atIndex:1];
  [encoder setBytes:&uniforms length:sizeof(uniforms) atIndex:0];
  RSDispatch(encoder, seed, seeds);
  // The first step reaches as far as anything is measured; each halves it.
  int jump = 1;
  while (jump < (int)ceilf(uniforms.reach)) jump <<= 1;
  for (; jump >= 1; jump >>= 1) {
    [encoder setTexture:seeds atIndex:0];
    [encoder setTexture:other atIndex:1];
    [encoder setBytes:&jump length:sizeof(jump) atIndex:0];
    RSDispatch(encoder, step, other);
    id<MTLTexture> swap = seeds;
    seeds = other;
    other = swap;
  }
  [encoder setTexture:seeds atIndex:0];
  [encoder setTexture:coverage atIndex:1];
  [encoder setTexture:values atIndex:2];
  [encoder setTexture:field atIndex:3];
  [encoder setBytes:&uniforms length:sizeof(uniforms) atIndex:0];
  RSDispatch(encoder, measure, field);
  [encoder endEncoding];
  return YES;
}

BOOL RSEncodeDistanceField(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> coverage,
                           id<MTLTexture> values, simd_uint2 channels, float reach, id<MTLTexture> field) {
  return RSEncodeField(metal, commands, coverage, values, channels, reach, NO, field);
}

BOOL RSEncodeInsideDistanceField(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> coverage, uint32_t channel,
                                 float reach, id<MTLTexture> field) {
  return RSEncodeField(metal, commands, coverage, coverage, (simd_uint2){channel, channel}, reach, YES, field);
}

BOOL RSCopyEncodesSRGB(MTLPixelFormat format) {
  return format == MTLPixelFormatBGRA8Unorm || format == MTLPixelFormatRGBA8Unorm;
}

BOOL RSEncodeCopy(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source,
                  id<MTLTexture> destination, simd_uint2 origin) {
  NSString *fragment = RSCopyEncodesSRGB(destination.pixelFormat) ? @"RSCopySRGBFragment" : @"RSCopyFragment";
  id<MTLRenderPipelineState> pipeline = [metal pipelineWithVertex:@"RSFullScreenVertex"
                                                         fragment:fragment
                                                           format:destination.pixelFormat];
  if (!pipeline) return NO;
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = destination;
  BOOL covers = origin.x == 0 && origin.y == 0 && source.width >= destination.width && source.height >= destination.height;
  pass.colorAttachments[0].loadAction = covers ? MTLLoadActionDontCare : MTLLoadActionClear;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
  encoder.label = @"Copy";
  [encoder setRenderPipelineState:pipeline];
  NSUInteger width = MIN(source.width, destination.width - MIN(origin.x, destination.width));
  NSUInteger height = MIN(source.height, destination.height - MIN(origin.y, destination.height));
  if (!width || !height) {
    [encoder endEncoding];
    return YES;
  }
  [encoder setViewport:(MTLViewport){origin.x, origin.y, width, height, 0, 1}];
  [encoder setScissorRect:(MTLScissorRect){origin.x, origin.y, width, height}];
  [encoder setFragmentTexture:source atIndex:0];
  [encoder setFragmentBytes:&origin length:sizeof origin atIndex:0];
  [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
  [encoder endEncoding];
  return YES;
}

BOOL RSEncodeLinearCopy(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source, id<MTLTexture> destination) {
  if (!RSCopyEncodesSRGB(source.pixelFormat)) return RSEncodeCopy(metal, commands, source, destination, (simd_uint2){0, 0});
  id<MTLRenderPipelineState> pipeline = [metal pipelineWithVertex:@"RSFullScreenVertex"
                                                         fragment:@"RSDecodeSRGBFragment"
                                                           format:destination.pixelFormat];
  if (!pipeline) return NO;
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = destination;
  pass.colorAttachments[0].loadAction = MTLLoadActionDontCare;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
  encoder.label = @"Decode";
  [encoder setRenderPipelineState:pipeline];
  [encoder setFragmentTexture:source atIndex:0];
  [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
  [encoder endEncoding];
  return YES;
}

BOOL RSEncodeOver(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> top, id<MTLTexture> under,
                  id<MTLTexture> destination) {
  NSString *fragment = RSCopyEncodesSRGB(destination.pixelFormat) ? @"RSOverSRGBFragment" : @"RSOverFragment";
  id<MTLRenderPipelineState> pipeline = [metal pipelineWithVertex:@"RSFullScreenVertex"
                                                         fragment:fragment
                                                           format:destination.pixelFormat];
  if (!pipeline) return NO;
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = destination;
  pass.colorAttachments[0].loadAction = MTLLoadActionDontCare;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
  encoder.label = @"Over";
  [encoder setRenderPipelineState:pipeline];
  [encoder setFragmentTexture:top atIndex:0];
  [encoder setFragmentTexture:under atIndex:1];
  [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
  [encoder endEncoding];
  return YES;
}

BOOL RSEncodeAccumulate(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source, id<MTLTexture> sum,
                        float weight, BOOL first) {
  if (metal.device.readWriteTextureSupport < MTLReadWriteTextureTier2) return NO;
  id<MTLComputePipelineState> accumulate = [metal computePipelineWithFunction:@"RSAccumulate"];
  id<MTLComputeCommandEncoder> encoder = accumulate ? [commands computeCommandEncoder] : nil;
  if (!encoder) return NO;
  encoder.label = @"Accumulate";
  simd_float2 settings = {weight, first ? 1 : 0};
  [encoder setComputePipelineState:accumulate];
  [encoder setTexture:source atIndex:0];
  [encoder setTexture:sum atIndex:1];
  [encoder setBytes:&settings length:sizeof settings atIndex:0];
  RSDispatch(encoder, accumulate, sum);
  [encoder endEncoding];
  return YES;
}

BOOL RSEncodeDownsample(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source, simd_int2 origin,
                        uint32_t factor, RSDownsampleMode mode, id<MTLTexture> destination) {
  id<MTLComputePipelineState> downsample = factor ? [metal computePipelineWithFunction:@"RSDownsample"] : nil;
  id<MTLComputeCommandEncoder> encoder = downsample ? [commands computeCommandEncoder] : nil;
  if (!encoder) return NO;
  // Matches RSDownsampleSettings in RenderSupport.metal.
  struct {
    simd_int2 origin;
    uint32_t factor, mode;
  } settings = {origin, factor, mode};
  encoder.label = @"Downsample";
  [encoder setTexture:source atIndex:0];
  [encoder setTexture:destination atIndex:1];
  [encoder setBytes:&settings length:sizeof settings atIndex:0];
  RSDispatch(encoder, downsample, destination);
  [encoder endEncoding];
  return YES;
}

BOOL RSEncodeSmear(RSMetal *metal, id<MTLCommandBuffer> commands, id<MTLTexture> source, id<MTLTexture> owners,
                   id<MTLTexture> claims, uint32_t claimShift, RSSmearPlacement placement, NSData *motions,
                   id<MTLTexture> destination) {
  NSUInteger count = motions.length / (2 * sizeof(simd_float4));
  id<MTLComputePipelineState> smear = count ? [metal computePipelineWithFunction:@"RSSmear"] : nil;
  id<MTLComputeCommandEncoder> encoder = smear ? [commands computeCommandEncoder] : nil;
  if (!encoder) return NO;
  // Matches RSSmearSettings in RenderSupport.metal.
  struct {
    simd_float2 pixel, origin;
    simd_float4 ownerFrame, ownerMap, ownerShift;
    uint32_t motions, claimed, claimShift;
  } settings = {placement.pixel,      placement.origin, placement.ownerFrame, placement.ownerMap,
                placement.ownerShift, (uint32_t)count,  claims != nil,        claimShift};
  encoder.label = @"Smear";
  [encoder setComputePipelineState:smear];
  [encoder setTexture:source atIndex:0];
  [encoder setTexture:owners atIndex:1];
  [encoder setTexture:destination atIndex:2];
  // Unread without claims, but a texture must be bound.
  [encoder setTexture:claims ?: source atIndex:3];
  [encoder setBytes:&settings length:sizeof settings atIndex:0];
  id<MTLBuffer> motionBuffer = [metal.device newBufferWithBytes:motions.bytes length:motions.length options:MTLResourceStorageModeShared];
  if (!motionBuffer) {
    [encoder endEncoding];
    return NO;
  }
  [encoder setBuffer:motionBuffer offset:0 atIndex:1];
  RSDispatch(encoder, smear, destination);
  [encoder endEncoding];
  return YES;
}
