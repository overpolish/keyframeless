/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMetal.h"

@implementation TextMetal {
  id<MTLLibrary> _library;
  NSMutableDictionary<NSString *, id<MTLRenderPipelineState>> *_pipelines;
}

+ (instancetype)metalForRegistryID:(uint64_t)registryID {
  static NSMutableDictionary<NSNumber *, TextMetal *> *devices;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ devices = [NSMutableDictionary dictionary]; });
  @synchronized(devices) {
    TextMetal *metal = devices[@(registryID)];
    if (metal) return metal;
    for (id<MTLDevice> device in MTLCopyAllDevices()) {
      if (device.registryID != registryID) continue;
      metal = [[TextMetal alloc] initWithDevice:device];
      if (metal) devices[@(registryID)] = metal;
      return metal;
    }
    return nil;
  }
}

- (instancetype)initWithDevice:(id<MTLDevice>)device {
  if (!(self = [super init])) return nil;
  _device = device;
  _queue = [device newCommandQueue];
  // The shaders compile into the service's own bundle (docs/host/rendering.md).
  _library = [device newDefaultLibraryWithBundle:[NSBundle bundleForClass:TextMetal.class] error:NULL];
  _pipelines = [NSMutableDictionary dictionary];
  return _queue && _library ? self : nil;
}

- (id<MTLRenderPipelineState>)pipelineWithVertex:(NSString *)vertex
                                        fragment:(NSString *)fragment
                                          format:(MTLPixelFormat)format
                                         blended:(BOOL)blended {
  NSString *key = [NSString stringWithFormat:@"%@ %@ %lu %d", vertex, fragment, (unsigned long)format, blended];
  @synchronized(self) {
    id<MTLRenderPipelineState> pipeline = _pipelines[key];
    if (pipeline) return pipeline;
    MTLRenderPipelineDescriptor *descriptor = [[MTLRenderPipelineDescriptor alloc] init];
    descriptor.vertexFunction = [_library newFunctionWithName:vertex];
    descriptor.fragmentFunction = [_library newFunctionWithName:fragment];
    MTLRenderPipelineColorAttachmentDescriptor *colour = descriptor.colorAttachments[0];
    colour.pixelFormat = format;
    if (blended) {
      colour.blendingEnabled = YES;
      colour.sourceRGBBlendFactor = colour.sourceAlphaBlendFactor = MTLBlendFactorOne;
      colour.destinationRGBBlendFactor = colour.destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
    }
    pipeline = [_device newRenderPipelineStateWithDescriptor:descriptor error:NULL];
    if (pipeline) _pipelines[key] = pipeline;
    return pipeline;
  }
}

@end
