/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "RSRaster.h"

BOOL RSDrawRaster(RSMetal *metal, id<MTLTexture> output, RSRaster raster, simd_uint2 origin, NSString *label) {
  id<MTLTexture> source = nil;
  if (raster.pixels && raster.width && raster.height) {
    MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
                                                                                         width:raster.width
                                                                                        height:raster.height
                                                                                     mipmapped:NO];
    descriptor.storageMode = MTLStorageModeShared;
    descriptor.usage = MTLTextureUsageShaderRead;
    source = [metal.device newTextureWithDescriptor:descriptor];
    if (!source) return NO;
    [source replaceRegion:MTLRegionMake2D(0, 0, raster.width, raster.height)
              mipmapLevel:0
                withBytes:raster.pixels
              bytesPerRow:raster.bytesPerRow];
  }
  id<MTLRenderPipelineState> pipeline =
      source ? [metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"RSRasterFragment" format:output.pixelFormat]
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
    // the raster's offset in rows as well as columns.
    NSUInteger width = MIN(raster.width, output.width - MIN(origin.x, output.width));
    NSUInteger height = MIN(raster.height, output.height - MIN(origin.y, output.height));
    if (width && height) {
      [encoder setRenderPipelineState:pipeline];
      [encoder setScissorRect:(MTLScissorRect){origin.x, origin.y, width, height}];
      [encoder setFragmentTexture:source atIndex:0];
      [encoder setFragmentBytes:&origin length:sizeof(origin) atIndex:0];
      [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    }
  }
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
  return buffer.status == MTLCommandBufferStatusCompleted;
}
