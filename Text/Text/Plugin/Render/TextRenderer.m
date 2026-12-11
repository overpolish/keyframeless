/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRenderer.h"

#import <Metal/Metal.h>

#import "TextRaster.h"

static NSError *TextRenderError(NSString *description) {
  return [NSError errorWithDomain:FxPlugErrorDomain
                             code:kFxError_InvalidParameter
                         userInfo:@{NSLocalizedDescriptionKey : description}];
}

// The host names the GPU for each tile by registry ID, and the queue and
// pipelines are costly to create, so both are kept per device. The pipeline
// also depends on the output pixel format, which the host may vary.
@interface TextDeviceResources : NSObject
@property(nonatomic) id<MTLCommandQueue> queue;
@property(nonatomic) id<MTLLibrary> library;
@property(nonatomic) NSMutableDictionary<NSNumber *, id<MTLRenderPipelineState>> *pipelines;
@end
@implementation TextDeviceResources
@end

static TextDeviceResources *TextResourcesForDevice(uint64_t registryID) {
  static NSMutableDictionary<NSNumber *, TextDeviceResources *> *devices;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ devices = [NSMutableDictionary dictionary]; });
  @synchronized(devices) {
    TextDeviceResources *resources = devices[@(registryID)];
    if (resources) return resources;
    for (id<MTLDevice> device in MTLCopyAllDevices()) {
      if (device.registryID != registryID) continue;
      resources = [[TextDeviceResources alloc] init];
      resources.queue = [device newCommandQueue];
      // The shaders compile into the service's own bundle, not the host's.
      resources.library = [device newDefaultLibraryWithBundle:[NSBundle bundleForClass:TextDeviceResources.class]
                                                        error:NULL];
      resources.pipelines = [NSMutableDictionary dictionary];
      if (!resources.queue || !resources.library) return nil;
      devices[@(registryID)] = resources;
      return resources;
    }
    return nil;
  }
}

static id<MTLRenderPipelineState> TextPipeline(TextDeviceResources *resources, MTLPixelFormat format) {
  @synchronized(resources) {
    id<MTLRenderPipelineState> pipeline = resources.pipelines[@(format)];
    if (pipeline) return pipeline;
    MTLRenderPipelineDescriptor *descriptor = [[MTLRenderPipelineDescriptor alloc] init];
    descriptor.vertexFunction = [resources.library newFunctionWithName:@"textVertex"];
    descriptor.fragmentFunction = [resources.library newFunctionWithName:@"textFragment"];
    descriptor.colorAttachments[0].pixelFormat = format;
    pipeline = [resources.queue.device newRenderPipelineStateWithDescriptor:descriptor error:NULL];
    if (pipeline) resources.pipelines[@(format)] = pipeline;
    return pipeline;
  }
}

BOOL TextRenderTile(NSString *text, FxImageTile *destination, NSError **error) {
  TextDeviceResources *resources = TextResourcesForDevice(destination.deviceRegistryID);
  id<MTLDevice> device = resources.queue.device;
  id<MTLTexture> output = device ? [destination metalTextureForDevice:device] : nil;
  id<MTLRenderPipelineState> pipeline = output ? TextPipeline(resources, output.pixelFormat) : nil;
  if (!pipeline) {
    if (error) *error = TextRenderError(@"The output tile has no usable Metal device.");
    return NO;
  }

  FxRect image = destination.imagePixelBounds, tile = destination.tilePixelBounds;
  size_t width = output.width, height = output.height, bytesPerRow = width * 4;
  NSMutableData *pixels = [NSMutableData dataWithLength:bytesPerRow * height];
  CGRect tileRect = CGRectMake(tile.left, tile.bottom, width, height);
  CGRect imageRect = CGRectMake(image.left, image.bottom, image.right - image.left, image.top - image.bottom);
  if (!TextRasterizeTile(text, imageRect, tileRect, pixels.mutableBytes, bytesPerRow)) {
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

  id<MTLCommandBuffer> buffer = [resources.queue commandBuffer];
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
