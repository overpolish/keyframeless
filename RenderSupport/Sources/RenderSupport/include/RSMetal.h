/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>

NS_ASSUME_NONNULL_BEGIN

// The Metal objects one GPU needs, created once per process and shared by
// everything that draws on it. A host names the GPU for each image by
// registry ID; pipelines also depend on the pixel format the host chose.
@interface RSMetal : NSObject
// The shared objects for the GPU a host names, with the plugin's default
// Metal library.
+ (nullable instancetype)metalForRegistryID:(uint64_t)registryID;
// Objects for a device and library supplied by the caller, as tests do with
// a library compiled from the package's shader source.
- (nullable instancetype)initWithDevice:(id<MTLDevice>)device library:(id<MTLLibrary>)library;
@property(nonatomic, readonly) id<MTLDevice> device;
@property(nonatomic, readonly) id<MTLCommandQueue> queue;
// A pipeline from the library. Packages ship their shaders as source the
// plugin includes, so everything compiles into the plugin's one library.
// Fragments are written as they are, replacing what the target held.
- (nullable id<MTLRenderPipelineState>)pipelineWithVertex:(NSString *)vertex
                                                 fragment:(NSString *)fragment
                                                   format:(MTLPixelFormat)format;
// The same with premultiplied fragments drawn over what the target holds, for
// passes that layer several draws.
- (nullable id<MTLRenderPipelineState>)blendingPipelineWithVertex:(NSString *)vertex
                                                         fragment:(NSString *)fragment
                                                           format:(MTLPixelFormat)format;
// A compute pipeline from the library, nil for a missing function.
- (nullable id<MTLComputePipelineState>)computePipelineWithFunction:(NSString *)function;
// A texture only the GPU touches, for intermediate passes to render into,
// sample and write from compute kernels.
- (nullable id<MTLTexture>)scratchTextureWithFormat:(MTLPixelFormat)format width:(NSUInteger)width height:(NSUInteger)height;
@end

NS_ASSUME_NONNULL_END
