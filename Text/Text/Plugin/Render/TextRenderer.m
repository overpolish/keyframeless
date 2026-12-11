/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRenderer.h"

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

  FxRect image = destination.imagePixelBounds, tile = destination.tilePixelBounds;
  size_t width = output.width, height = output.height, bytesPerRow = width * 4;
  NSMutableData *pixels = [NSMutableData dataWithLength:bytesPerRow * height];
  CGRect tileRect = CGRectMake(tile.left, tile.bottom, width, height);
  CGRect imageRect = CGRectMake(image.left, image.bottom, image.right - image.left, image.top - image.bottom);
  if (!TextRasterizeTile(text, position, imageRect, tileRect, pixels.mutableBytes, bytesPerRow)) {
    if (error) *error = TextRenderError(@"The text could not be laid out for this tile.");
    return NO;
  }

  MTLTextureDescriptor *descriptor =
      [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
                                                         width:width
                                                        height:height
                                                     mipmapped:NO];
  descriptor.storageMode = MTLStorageModeShared;
  descriptor.usage = MTLTextureUsageShaderRead;
  id<MTLTexture> raster = [device newTextureWithDescriptor:descriptor];
  [raster replaceRegion:MTLRegionMake2D(0, 0, width, height)
            mipmapLevel:0
              withBytes:pixels.bytes
            bytesPerRow:bytesPerRow];

  id<MTLCommandBuffer> buffer = [metal.queue commandBuffer];
  buffer.label = @"Text Render";
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = output;
  pass.colorAttachments[0].loadAction = MTLLoadActionDontCare;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
  [encoder setRenderPipelineState:pipeline];
  [encoder setFragmentTexture:raster atIndex:0];
  [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
  if (buffer.status != MTLCommandBufferStatusCompleted) {
    if (error) *error = TextRenderError(@"The GPU could not draw the text.");
    return NO;
  }
  return YES;
}
