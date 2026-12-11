/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "OSCBoxDrawing.h"

#import "ControlGeometry.h"
#import "RSMetal.h"

BOOL OSCDrawBoxes(RSMetal *metal, id<MTLTexture> texture, const OSCBoxShape *_Nullable shapes, NSUInteger count) {
  if (!shapes) count = 0;
  id<MTLRenderPipelineState> pipeline =
      count ? [metal pipelineWithVertex:@"OSCControlVertex" fragment:@"OSCBoxFragment" format:texture.pixelFormat]
            : nil;
  if (count && !pipeline) return NO;
  id<MTLCommandBuffer> buffer = [metal.queue commandBuffer];
  if (!buffer) return NO;
  buffer.label = @"On-Screen Control";
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = texture;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
  // Canvas coordinates are the surface's pixels (docs/host/on-screen-controls.md).
  CGSize surface = CGSizeMake(texture.width, texture.height);
  if (count) [encoder setRenderPipelineState:pipeline];
  for (NSUInteger i = 0; i < count; ++i) {
    const OSCBoxShape *shape = &shapes[i];
    CGPoint corners[4];
    for (int c = 0; c < 4; ++c) corners[c] = CGPointMake(shape->corners[c].x, shape->corners[c].y);
    simd_float2 quad[6];
    ControlCoveringQuad(corners, shape->lineWidth / 2 + shape->edgeWidth + 1, surface, quad);
    [encoder setVertexBytes:quad length:sizeof(quad) atIndex:0];
    [encoder setFragmentBytes:shape length:sizeof(*shape) atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
  }
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
  return buffer.status == MTLCommandBufferStatusCompleted;
}
