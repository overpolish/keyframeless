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

static id<MTLTexture> RSUploadMask(RSMetal *metal, RSMask mask) {
  if (!mask.coverage || !mask.width || !mask.height) return nil;
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm
                                                                                       width:mask.width
                                                                                      height:mask.height
                                                                                   mipmapped:NO];
  descriptor.storageMode = MTLStorageModeShared;
  descriptor.usage = MTLTextureUsageShaderRead;
  id<MTLTexture> source = [metal.device newTextureWithDescriptor:descriptor];
  [source replaceRegion:MTLRegionMake2D(0, 0, mask.width, mask.height)
            mipmapLevel:0
              withBytes:mask.coverage
            bytesPerRow:mask.bytesPerRow];
  return source;
}

BOOL RSDrawMasks(RSMetal *metal, id<MTLTexture> output, const RSMaskLayer *layers, NSUInteger count,
                 NSString *label) {
  if (!layers) count = 0;
  NSMutableArray<id<MTLTexture>> *sources = [NSMutableArray arrayWithCapacity:count];
  for (NSUInteger i = 0; i < count; ++i) {
    id<MTLTexture> source = RSUploadMask(metal, layers[i].mask);
    if (layers[i].mask.coverage && layers[i].mask.width && layers[i].mask.height && !source) return NO;
    [sources addObject:source ?: (id<MTLTexture>)NSNull.null];
  }
  id<MTLRenderPipelineState> pipeline =
      count ? [metal blendingPipelineWithVertex:@"RSFullScreenVertex" fragment:@"RSMaskFragment" format:output.pixelFormat]
            : nil;
  if (count && !pipeline) return NO;

  id<MTLCommandBuffer> buffer = [metal.queue commandBuffer];
  if (!buffer) return NO;
  buffer.label = label;
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = output;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
  if (pipeline) [encoder setRenderPipelineState:pipeline];
  for (NSUInteger i = 0; i < count; ++i) {
    id<MTLTexture> source = sources[i];
    if ((id)source == NSNull.null) continue;
    // The output's rows also start at its bottom, so the scissor's origin is
    // the mask's offset in rows as well as columns.
    simd_uint2 origin = layers[i].origin;
    NSUInteger width = MIN(source.width, output.width - MIN(origin.x, output.width));
    NSUInteger height = MIN(source.height, output.height - MIN(origin.y, output.height));
    if (!width || !height) continue;
    RSMaskUniforms uniforms = {layers[i].colour, origin};
    [encoder setScissorRect:(MTLScissorRect){origin.x, origin.y, width, height}];
    [encoder setFragmentTexture:source atIndex:0];
    [encoder setFragmentBytes:&uniforms length:sizeof(uniforms) atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
  }
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
  return buffer.status == MTLCommandBufferStatusCompleted;
}
