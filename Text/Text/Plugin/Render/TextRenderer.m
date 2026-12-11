/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRenderer.h"

#import <simd/simd.h>

#import "TextLayout.h"
#import "TextMetal.h"
#import "TextRaster.h"

static NSError *TextRenderError(NSString *description) {
  return [NSError errorWithDomain:FxPlugErrorDomain
                             code:kFxError_InvalidParameter
                         userInfo:@{NSLocalizedDescriptionKey : description}];
}

BOOL TextRenderTile(NSString *text, CGPoint position, FxImageTile *destination, NSError **error) {
  TextMetal *metal = [TextMetal metalForRegistryID:destination.deviceRegistryID];
  id<MTLDevice> device = metal.device;
  id<MTLTexture> output = device ? [destination metalTextureForDevice:device] : nil;
  id<MTLRenderPipelineState> pipeline =
      output ? [metal pipelineWithVertex:@"textVertex" fragment:@"textFragment" format:output.pixelFormat blended:NO]
             : nil;
  if (!pipeline) {
    if (error) *error = TextRenderError(@"The output tile has no usable Metal device.");
    return NO;
  }

  // Only the part of the tile the text can mark is drawn on the CPU and
  // uploaded; the rest is cleared on the GPU. Uploading whole frames cost
  // 17 ms a frame at 4K and made the text lag the on-screen control while
  // the canvas zoomed.
  FxRect image = destination.imagePixelBounds, tile = destination.tilePixelBounds;
  CGRect tileRect = CGRectMake(tile.left, tile.bottom, output.width, output.height);
  CGRect imageRect = CGRectMake(image.left, image.bottom, image.right - image.left, image.top - image.bottom);
  CGRect region = TextLayoutDrawBounds(text, imageRect.size, position);
  if (!CGRectIsNull(region))
    region = CGRectIntersection(CGRectIntegral(CGRectOffset(region, imageRect.origin.x, imageRect.origin.y)), tileRect);

  id<MTLTexture> raster = nil;
  simd_uint2 origin = {0, 0};
  if (!CGRectIsNull(region) && !CGRectIsEmpty(region)) {
    size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region), bytesPerRow = width * 4;
    NSMutableData *pixels = [NSMutableData dataWithLength:bytesPerRow * height];
    if (!TextRasterizeTile(text, position, imageRect, region, pixels.mutableBytes, bytesPerRow)) {
      if (error) *error = TextRenderError(@"The text could not be laid out for this tile.");
      return NO;
    }
    MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
                                                                                         width:width
                                                                                        height:height
                                                                                     mipmapped:NO];
    descriptor.storageMode = MTLStorageModeShared;
    descriptor.usage = MTLTextureUsageShaderRead;
    raster = [device newTextureWithDescriptor:descriptor];
    [raster replaceRegion:MTLRegionMake2D(0, 0, width, height) mipmapLevel:0 withBytes:pixels.bytes bytesPerRow:bytesPerRow];
    // Both the region raster and the output store their bottom row first, so
    // the region's offset in the tile is also its offset in texture rows.
    origin = (simd_uint2){(uint)(CGRectGetMinX(region) - tileRect.origin.x),
                          (uint)(CGRectGetMinY(region) - tileRect.origin.y)};
  }

  id<MTLCommandBuffer> buffer = [metal.queue commandBuffer];
  buffer.label = @"Text Render";
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = output;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
  if (raster) {
    [encoder setRenderPipelineState:pipeline];
    [encoder setScissorRect:(MTLScissorRect){origin.x, origin.y, raster.width, raster.height}];
    [encoder setFragmentTexture:raster atIndex:0];
    [encoder setFragmentBytes:&origin length:sizeof(origin) atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
  }
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
  if (buffer.status != MTLCommandBufferStatusCompleted) {
    if (error) *error = TextRenderError(@"The GPU could not draw the text.");
    return NO;
  }
  return YES;
}
