/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "OSCDrawing.h"

#import "ControlGeometry.h"
#import "RSMetal.h"

BOOL OSCDrawControls(RSMetal *metal, id<MTLTexture> texture, const OSCBoxShape *_Nullable boxes, NSUInteger boxCount,
                     const OSCHandleShape *_Nullable handles, NSUInteger handleCount,
                     const OSCFillShape *_Nullable fills, NSUInteger fillCount) {
  if (!boxes) boxCount = 0;
  if (!handles) handleCount = 0;
  if (!fills) fillCount = 0;
  MTLPixelFormat format = texture.pixelFormat;
  id<MTLRenderPipelineState> boxPipeline =
      boxCount ? [metal pipelineWithVertex:@"OSCControlVertex" fragment:@"OSCBoxFragment" format:format] : nil;
  id<MTLRenderPipelineState> handlePipeline =
      handleCount ? [metal pipelineWithVertex:@"OSCControlVertex" fragment:@"OSCHandleFragment" format:format] : nil;
  id<MTLRenderPipelineState> fillPipeline =
      fillCount ? [metal pipelineWithVertex:@"OSCControlVertex" fragment:@"OSCFillFragment" format:format] : nil;
  if ((boxCount && !boxPipeline) || (handleCount && !handlePipeline) || (fillCount && !fillPipeline)) return NO;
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
  simd_float2 quad[6];
  if (boxCount) [encoder setRenderPipelineState:boxPipeline];
  for (NSUInteger i = 0; i < boxCount; ++i) {
    const OSCBoxShape *shape = &boxes[i];
    CGPoint corners[4];
    for (int c = 0; c < 4; ++c) corners[c] = CGPointMake(shape->corners[c].x, shape->corners[c].y);
    ControlCoveringQuad(corners, shape->lineWidth / 2 + shape->edgeWidth + 1, surface, quad);
    [encoder setVertexBytes:quad length:sizeof(quad) atIndex:0];
    [encoder setFragmentBytes:shape length:sizeof(*shape) atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
  }
  // Handles come second, so each sits on top of its box's line.
  if (handleCount) [encoder setRenderPipelineState:handlePipeline];
  for (NSUInteger i = 0; i < handleCount; ++i) {
    const OSCHandleShape *shape = &handles[i];
    simd_float2 along = shape->axis * (shape->length * 0.5f), across = {-shape->axis.y, shape->axis.x};
    across *= shape->thickness * 0.5f;
    simd_float2 c = shape->centre;
    simd_float2 points[4] = {c - along - across, c + along - across, c + along + across, c - along + across};
    CGPoint corners[4];
    for (int k = 0; k < 4; ++k) corners[k] = CGPointMake(points[k].x, points[k].y);
    ControlCoveringQuad(corners, shape->edgeWidth + 1, surface, quad);
    [encoder setVertexBytes:quad length:sizeof(quad) atIndex:0];
    [encoder setFragmentBytes:shape length:sizeof(*shape) atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
  }
  if (fillCount) [encoder setRenderPipelineState:fillPipeline];
  for (NSUInteger i = 0; i < fillCount; ++i) {
    const OSCFillShape *shape = &fills[i];
    CGPoint corners[4];
    for (int c = 0; c < 4; ++c) corners[c] = CGPointMake(shape->corners[c].x, shape->corners[c].y);
    ControlCoveringQuad(corners, 1, surface, quad);
    [encoder setVertexBytes:quad length:sizeof(quad) atIndex:0];
    [encoder setFragmentBytes:shape length:sizeof(*shape) atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
  }
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
  return buffer.status == MTLCommandBufferStatusCompleted;
}
