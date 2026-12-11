/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextPlugin.h"

#import <Metal/Metal.h>

// The host names the GPU for each tile by registry ID, and creating a command
// queue per frame is wasteful, so one queue is kept per device.
static id<MTLCommandQueue> TextCommandQueue(uint64_t registryID) {
  static NSMutableDictionary<NSNumber *, id<MTLCommandQueue>> *queues;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ queues = [NSMutableDictionary dictionary]; });
  @synchronized(queues) {
    id<MTLCommandQueue> queue = queues[@(registryID)];
    if (queue) return queue;
    for (id<MTLDevice> device in MTLCopyAllDevices()) {
      if (device.registryID != registryID) continue;
      queue = [device newCommandQueue];
      if (queue) queues[@(registryID)] = queue;
      return queue;
    }
    return nil;
  }
}

@implementation TextPlugin {
  __weak id<PROAPIAccessing> _apiManager;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager {
  if ((self = [super init])) _apiManager = apiManager;
  return self;
}

- (BOOL)properties:(NSDictionary *_Nonnull *)properties error:(NSError *_Nullable *)error {
  *properties = @{
    kFxPropertyKey_MayRemapTime : @NO,
    kFxPropertyKey_PixelTransformSupport : @(kFxPixelTransform_ScaleTranslate),
    kFxPropertyKey_VariesWhenParamsAreStatic : @NO,
  };
  return YES;
}

- (BOOL)addParametersWithError:(NSError **)error {
  return YES;
}

- (BOOL)pluginState:(NSData *_Nonnull *_Nullable)pluginState
             atTime:(CMTime)renderTime
            quality:(FxQuality)qualityLevel
              error:(NSError **)error {
  *pluginState = [NSData data];
  return YES;
}

- (BOOL)destinationImageRect:(FxRect *)destinationImageRect
                sourceImages:(NSArray<FxImageTile *> *)sourceImages
            destinationImage:(FxImageTile *)destinationImage
                 pluginState:(NSData *)pluginState
                      atTime:(CMTime)renderTime
                       error:(NSError **)outError {
  *destinationImageRect = destinationImage.imagePixelBounds;
  return YES;
}

// A generator has no inputs, so the host never asks; answering with the tile
// itself keeps the request harmless if it does.
- (BOOL)sourceTileRect:(FxRect *)sourceTileRect
      sourceImageIndex:(NSUInteger)sourceImageIndex
          sourceImages:(NSArray<FxImageTile *> *)sourceImages
   destinationTileRect:(FxRect)destinationTileRect
      destinationImage:(FxImageTile *)destinationImage
           pluginState:(NSData *)pluginState
                atTime:(CMTime)renderTime
                 error:(NSError **)outError {
  *sourceTileRect = destinationTileRect;
  return YES;
}

// The host hands over a tile whose previous contents are undefined, so even
// an empty frame has to be cleared to transparent.
- (BOOL)renderDestinationImage:(FxImageTile *)destinationImage
                  sourceImages:(NSArray<FxImageTile *> *)sourceImages
                   pluginState:(NSData *)pluginState
                        atTime:(CMTime)renderTime
                         error:(NSError **)outError {
  id<MTLCommandQueue> queue = TextCommandQueue(destinationImage.deviceRegistryID);
  id<MTLTexture> output = [destinationImage metalTextureForDevice:queue.device];
  id<MTLCommandBuffer> buffer = [queue commandBuffer];
  if (!output || !buffer) {
    if (outError)
      *outError = [NSError errorWithDomain:FxPlugErrorDomain
                                      code:kFxError_InvalidParameter
                                  userInfo:@{NSLocalizedDescriptionKey : @"No Metal device for the output tile."}];
    return NO;
  }
  buffer.label = @"Text Render";
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = output;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  [[buffer renderCommandEncoderWithDescriptor:pass] endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
  return buffer.status == MTLCommandBufferStatusCompleted;
}

@end
