/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "RSMetal.h"

@implementation RSMetal {
  id<MTLLibrary> _library;
  NSMutableDictionary<NSString *, id<MTLRenderPipelineState>> *_pipelines;
  NSMutableDictionary<NSString *, id<MTLComputePipelineState>> *_kernels;
}

+ (instancetype)metalForRegistryID:(uint64_t)registryID {
  static NSMutableDictionary<NSNumber *, RSMetal *> *devices;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ devices = [NSMutableDictionary dictionary]; });
  @synchronized(devices) {
    RSMetal *metal = devices[@(registryID)];
    if (metal) return metal;
    for (id<MTLDevice> device in MTLCopyAllDevices()) {
      if (device.registryID != registryID) continue;
      // The package links statically into the plugin, so its class lives in
      // the plugin's bundle, next to the plugin's default library
      // (docs/host/rendering.md).
      id<MTLLibrary> library = [device newDefaultLibraryWithBundle:[NSBundle bundleForClass:RSMetal.class] error:NULL];
      metal = library ? [[RSMetal alloc] initWithDevice:device library:library] : nil;
      if (metal) devices[@(registryID)] = metal;
      return metal;
    }
    return nil;
  }
}

- (instancetype)initWithDevice:(id<MTLDevice>)device library:(id<MTLLibrary>)library {
  if (!(self = [super init])) return nil;
  _device = device;
  _queue = [device newCommandQueue];
  _library = library;
  _pipelines = [NSMutableDictionary dictionary];
  _kernels = [NSMutableDictionary dictionary];
  return _queue ? self : nil;
}

- (id<MTLRenderPipelineState>)pipelineWithVertex:(NSString *)vertex
                                        fragment:(NSString *)fragment
                                          format:(MTLPixelFormat)format {
  return [self pipelineWithVertex:vertex fragment:fragment format:format blending:NO];
}

- (id<MTLRenderPipelineState>)blendingPipelineWithVertex:(NSString *)vertex
                                                fragment:(NSString *)fragment
                                                  format:(MTLPixelFormat)format {
  return [self pipelineWithVertex:vertex fragment:fragment format:format blending:YES];
}

- (id<MTLRenderPipelineState>)pipelineWithVertex:(NSString *)vertex
                                        fragment:(NSString *)fragment
                                          format:(MTLPixelFormat)format
                                        blending:(BOOL)blending {
  NSString *key =
      [NSString stringWithFormat:@"%@ %@ %lu %d", vertex, fragment, (unsigned long)format, blending];
  @synchronized(self) {
    id<MTLRenderPipelineState> pipeline = _pipelines[key];
    if (pipeline) return pipeline;
    id<MTLFunction> vertexFunction = [_library newFunctionWithName:vertex];
    id<MTLFunction> fragmentFunction = [_library newFunctionWithName:fragment];
    // Metal accepts a pipeline with no fragment stage, which would draw
    // nothing; a misspelt name has to fail instead.
    if (!vertexFunction || !fragmentFunction) return nil;
    MTLRenderPipelineDescriptor *descriptor = [[MTLRenderPipelineDescriptor alloc] init];
    descriptor.vertexFunction = vertexFunction;
    descriptor.fragmentFunction = fragmentFunction;
    descriptor.colorAttachments[0].pixelFormat = format;
    if (blending) {
      MTLRenderPipelineColorAttachmentDescriptor *attachment = descriptor.colorAttachments[0];
      attachment.blendingEnabled = YES;
      attachment.sourceRGBBlendFactor = attachment.sourceAlphaBlendFactor = MTLBlendFactorOne;
      attachment.destinationRGBBlendFactor = attachment.destinationAlphaBlendFactor =
          MTLBlendFactorOneMinusSourceAlpha;
    }
    pipeline = [_device newRenderPipelineStateWithDescriptor:descriptor error:NULL];
    if (pipeline) _pipelines[key] = pipeline;
    return pipeline;
  }
}

- (id<MTLComputePipelineState>)computePipelineWithFunction:(NSString *)function {
  @synchronized(self) {
    id<MTLComputePipelineState> kernel = _kernels[function];
    if (kernel) return kernel;
    id<MTLFunction> code = [_library newFunctionWithName:function];
    kernel = code ? [_device newComputePipelineStateWithFunction:code error:NULL] : nil;
    if (kernel) _kernels[function] = kernel;
    return kernel;
  }
}

- (id<MTLTexture>)scratchTextureWithFormat:(MTLPixelFormat)format width:(NSUInteger)width height:(NSUInteger)height {
  if (!width || !height) return nil;
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format
                                                                                       width:width
                                                                                      height:height
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite;
  descriptor.storageMode = MTLStorageModePrivate;
  return [_device newTextureWithDescriptor:descriptor];
}

@end
