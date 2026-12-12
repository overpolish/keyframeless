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
// One of a few queues, taken in turn, for work a host may ask for on several
// threads at once: renders that each wait for their own GPU work then run side
// by side rather than queueing behind one another on one queue, as Apple's
// FxPlug template takes a queue per render from a cache.
- (id<MTLCommandQueue>)nextQueue;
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
// A texture only the GPU touches, for passes to render into, sample and write
// from compute kernels, kept by whoever asked for it.
- (nullable id<MTLTexture>)textureWithFormat:(MTLPixelFormat)format width:(NSUInteger)width height:(NSUInteger)height;
// The same for work within `commands` alone: once `commands` completes, the
// texture goes back to be handed out again, so frames reuse the same few
// rather than allocating their own. What was in it before is undefined. The
// textures waiting stay within a memory budget, and are let go when the
// system runs short of memory or releaseScratchTextures is called.
- (nullable id<MTLTexture>)scratchTextureWithFormat:(MTLPixelFormat)format
                                              width:(NSUInteger)width
                                             height:(NSUInteger)height
                                        forCommands:(id<MTLCommandBuffer>)commands;
// Lets go of every scratch texture waiting to be handed out again, as a host
// does once nothing has drawn for a while.
- (void)releaseScratchTextures;
@end

NS_ASSUME_NONNULL_END
