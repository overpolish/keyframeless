/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "RSMask.h"

// Matches RSMaskUniforms in RenderSupport.metal.
typedef struct {
  simd_float4 colour;
  simd_uint2 origin;
} RSMaskUniforms;

BOOL RSDrawMask(RSMetal *metal, id<MTLTexture> output, RSMask mask, simd_uint2 origin, simd_float4 colour,
                NSString *label) {
  id<MTLTexture> source = nil;
  if (mask.coverage && mask.width && mask.height) {
    MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm
                                                                                         width:mask.width
                                                                                        height:mask.height
                                                                                     mipmapped:NO];
    descriptor.storageMode = MTLStorageModeShared;
    descriptor.usage = MTLTextureUsageShaderRead;
    source = [metal.device newTextureWithDescriptor:descriptor];
    if (!source) return NO;
    [source replaceRegion:MTLRegionMake2D(0, 0, mask.width, mask.height)
              mipmapLevel:0
                withBytes:mask.coverage
              bytesPerRow:mask.bytesPerRow];
  }
  id<MTLRenderPipelineState> pipeline =
      source ? [metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"RSMaskFragment" format:output.pixelFormat]
             : nil;
  if (source && !pipeline) return NO;

  id<MTLCommandBuffer> buffer = [metal.queue commandBuffer];
  if (!buffer) return NO;
  buffer.label = label;
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = output;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
  if (source) {
    // The output's rows also start at its bottom, so the scissor's origin is
    // the mask's offset in rows as well as columns.
    NSUInteger width = MIN(mask.width, output.width - MIN(origin.x, output.width));
    NSUInteger height = MIN(mask.height, output.height - MIN(origin.y, output.height));
    if (width && height) {
      RSMaskUniforms uniforms = {colour, origin};
      [encoder setRenderPipelineState:pipeline];
      [encoder setScissorRect:(MTLScissorRect){origin.x, origin.y, width, height}];
      [encoder setFragmentTexture:source atIndex:0];
      [encoder setFragmentBytes:&uniforms length:sizeof(uniforms) atIndex:0];
      [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    }
  }
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
  return buffer.status == MTLCommandBufferStatusCompleted;
}
