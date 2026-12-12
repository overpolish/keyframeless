/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "RSMetal.h"

// How much memory textures waiting to be handed out again may take.
static const NSUInteger RSPoolBudget = 128u << 20;
// How many queues renders take in turn.
static const NSUInteger RSQueueCount = 8;

@implementation RSMetal {
  id<MTLLibrary> _library;
  NSMutableDictionary<NSString *, id<MTLRenderPipelineState>> *_pipelines;
  NSMutableDictionary<NSString *, id<MTLComputePipelineState>> *_kernels;
  // Scratch textures waiting, by format and size, and the memory they take.
  NSMutableDictionary<NSString *, NSMutableArray<id<MTLTexture>> *> *_pool;
  NSUInteger _pooledBytes;
  NSArray<id<MTLCommandQueue>> *_queues;
  NSUInteger _nextQueue;
  dispatch_source_t _pressure;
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

- (id<MTLCommandQueue>)nextQueue {
  @synchronized(self) {
    if (!_queues) {
      NSMutableArray<id<MTLCommandQueue>> *queues = [NSMutableArray arrayWithObject:_queue];
      while (queues.count < RSQueueCount) {
        id<MTLCommandQueue> queue = [_device newCommandQueue];
        if (!queue) break;
        [queues addObject:queue];
      }
      _queues = queues;
    }
    return _queues[_nextQueue++ % _queues.count];
  }
}

- (id<MTLTexture>)textureWithFormat:(MTLPixelFormat)format width:(NSUInteger)width height:(NSUInteger)height {
  if (!width || !height) return nil;
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format
                                                                                       width:width
                                                                                      height:height
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite;
  descriptor.storageMode = MTLStorageModePrivate;
  return [_device newTextureWithDescriptor:descriptor];
}

static NSString *RSPoolKey(MTLPixelFormat format, NSUInteger width, NSUInteger height) {
  return [NSString stringWithFormat:@"%lu %lu %lu", (unsigned long)format, (unsigned long)width, (unsigned long)height];
}

- (id<MTLTexture>)scratchTextureWithFormat:(MTLPixelFormat)format
                                     width:(NSUInteger)width
                                    height:(NSUInteger)height
                               forCommands:(id<MTLCommandBuffer>)commands {
  if (!width || !height) return nil;
  NSString *key = RSPoolKey(format, width, height);
  id<MTLTexture> texture = nil;
  @synchronized(self) {
    NSMutableArray<id<MTLTexture>> *waiting = _pool[key];
    texture = waiting.lastObject;
    if (texture) {
      [waiting removeLastObject];
      _pooledBytes -= texture.allocatedSize;
    }
  }
  if (!texture) texture = [self textureWithFormat:format width:width height:height];
  if (!texture) return nil;
  __weak RSMetal *weakSelf = self;
  [commands addCompletedHandler:^(id<MTLCommandBuffer> __unused done) {
    [weakSelf returnTexture:texture key:key];
  }];
  return texture;
}

- (void)dealloc {
  if (_pressure) dispatch_source_cancel(_pressure);
}

- (void)releaseScratchTextures {
  @synchronized(self) {
    [_pool removeAllObjects];
    _pooledBytes = 0;
  }
}

// The pool empties when the system warns that memory is short, as an NSCache
// does; it is made with the first texture waiting.
- (void)watchMemoryPressure {
  if (_pressure) return;
  _pressure = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
                                     DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL,
                                     dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
  __weak RSMetal *weakSelf = self;
  dispatch_source_set_event_handler(_pressure, ^{
    [weakSelf releaseScratchTextures];
  });
  dispatch_resume(_pressure);
}

- (void)returnTexture:(id<MTLTexture>)texture key:(NSString *)key {
  @synchronized(self) {
    NSUInteger size = texture.allocatedSize;
    if (_pooledBytes + size > RSPoolBudget) return;
    if (!_pool) {
      _pool = [NSMutableDictionary dictionary];
      [self watchMemoryPressure];
    }
    NSMutableArray<id<MTLTexture>> *waiting = _pool[key] ?: (_pool[key] = [NSMutableArray array]);
    [waiting addObject:texture];
    _pooledBytes += size;
  }
}

@end
