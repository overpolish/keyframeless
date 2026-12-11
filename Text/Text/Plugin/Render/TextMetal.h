/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>

NS_ASSUME_NONNULL_BEGIN

// The Metal objects one GPU needs, created once and shared by the render and
// the on-screen control. The host names the GPU for each image by registry
// ID; pipelines also depend on the pixel format, which the host chooses.
@interface TextMetal : NSObject
+ (nullable instancetype)metalForRegistryID:(uint64_t)registryID;
@property(nonatomic, readonly) id<MTLDevice> device;
@property(nonatomic, readonly) id<MTLCommandQueue> queue;
// A pipeline from the plugin's own shaders. `blended` composites
// premultiplied colour over what is already in the target.
- (nullable id<MTLRenderPipelineState>)pipelineWithVertex:(NSString *)vertex
                                                 fragment:(NSString *)fragment
                                                   format:(MTLPixelFormat)format
                                                  blended:(BOOL)blended;
@end

NS_ASSUME_NONNULL_END
