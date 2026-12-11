/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import <Metal/Metal.h>

#import <assert.h>
#import <stdio.h>
#import <stdlib.h>

#import "TextShaderTypes.h"

static const int TargetSize = 64;

// Draws the control's box outline over the whole target and reads it back,
// first row first, which is canvas y = 0 as in the host.
static uint8_t *DrawBox(id<MTLDevice> device, id<MTLLibrary> library, TextControlBox box) {
  MTLRenderPipelineDescriptor *descriptor = [[MTLRenderPipelineDescriptor alloc] init];
  descriptor.vertexFunction = [library newFunctionWithName:@"textControlVertex"];
  descriptor.fragmentFunction = [library newFunctionWithName:@"textControlBox"];
  descriptor.colorAttachments[0].pixelFormat = MTLPixelFormatRGBA8Unorm;
  id<MTLRenderPipelineState> pipeline = [device newRenderPipelineStateWithDescriptor:descriptor error:NULL];
  assert(pipeline);
  MTLTextureDescriptor *target = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
                                                                                   width:TargetSize
                                                                                  height:TargetSize
                                                                               mipmapped:NO];
  target.usage = MTLTextureUsageRenderTarget;
  target.storageMode = MTLStorageModeShared;
  id<MTLTexture> texture = [device newTextureWithDescriptor:target];
  id<MTLCommandBuffer> buffer = [[device newCommandQueue] commandBuffer];
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = texture;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
  const float quad[12] = {-1, -1, 1, -1, -1, 1, -1, 1, 1, -1, 1, 1};
  [encoder setRenderPipelineState:pipeline];
  [encoder setVertexBytes:quad length:sizeof(quad) atIndex:0];
  [encoder setFragmentBytes:&box length:sizeof(box) atIndex:0];
  [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
  assert(buffer.status == MTLCommandBufferStatusCompleted);
  uint8_t *pixels = malloc(TargetSize * TargetSize * 4);
  [texture getBytes:pixels
        bytesPerRow:TargetSize * 4
         fromRegion:MTLRegionMake2D(0, 0, TargetSize, TargetSize)
        mipmapLevel:0];
  return pixels;
}

static const uint8_t *Pixel(const uint8_t *pixels, int x, int y) {
  return pixels + (y * TargetSize + x) * 4;
}

static TextControlBox Box(void) {
  return (TextControlBox){
      .corners = {{16, 16}, {48, 16}, {48, 48}, {16, 48}},
      .lineWidth = 2,
      .edgeWidth = 2,
      .lineColour = {1, 1, 1, 1},
      .edgeColour = {0, 0, 0, 0.45f},
  };
}

// The dark edge is one band: a pixel off a corner is no darker than one off the
// middle of a side. Overlapping translucent strokes doubled it at the corners.
static void testCornersAreNoDarkerThanSides(id<MTLDevice> device, id<MTLLibrary> library) {
  uint8_t *pixels = DrawBox(device, library, Box());
  uint8_t side = Pixel(pixels, 32, 14)[3], corner = Pixel(pixels, 14, 14)[3];
  assert(side > 100 && side < 125); // 0.45 of 255
  assert(corner <= side + 1);
  free(pixels);
}

// The line runs unbroken through the corners in the line colour.
static void testLineReachesTheCorners(id<MTLDevice> device, id<MTLLibrary> library) {
  uint8_t *pixels = DrawBox(device, library, Box());
  const int points[][2] = {{16, 16}, {47, 16}, {47, 47}, {16, 47}, {32, 16}, {16, 32}};
  for (int i = 0; i < 6; i++) {
    const uint8_t *p = Pixel(pixels, points[i][0], points[i][1]);
    assert(p[0] == 255 && p[3] == 255);
  }
  // Inside and well outside the box stay clear.
  assert(Pixel(pixels, 32, 32)[3] == 0 && Pixel(pixels, 2, 2)[3] == 0);
  free(pixels);
}

// Rounded, the line leaves the corner point and runs round the arc instead,
// while the sides stay where they were.
static void testRoundedCornersFollowTheArc(id<MTLDevice> device, id<MTLLibrary> library) {
  TextControlBox box = Box();
  box.cornerRadius = 6;
  uint8_t *pixels = DrawBox(device, library, box);
  // The arc's centre is 6 in from the corner; at 45 degrees the line is near (17.5, 17.5).
  assert(Pixel(pixels, 17, 17)[0] == 255);
  assert(Pixel(pixels, 16, 16)[0] < 128);
  assert(Pixel(pixels, 32, 16)[0] == 255 && Pixel(pixels, 16, 32)[0] == 255);
  free(pixels);
}

// A box the host has turned is measured in its own axes, so the line sits on
// its turned sides.
static void testTurnedBoxKeepsItsSides(id<MTLDevice> device, id<MTLLibrary> library) {
  const float c = cosf(M_PI / 6), s = sinf(M_PI / 6);
  const simd_float2 centre = {32, 32}, across = {12 * c, 12 * s}, up = {-8 * s, 8 * c};
  TextControlBox box = Box();
  box.corners[0] = centre - across - up;
  box.corners[1] = centre + across - up;
  box.corners[2] = centre + across + up;
  box.corners[3] = centre - across + up;
  box.cornerRadius = 3;
  uint8_t *pixels = DrawBox(device, library, box);
  const simd_float2 sides[2] = {centre - up, centre + across};
  for (int i = 0; i < 2; i++) assert(Pixel(pixels, (int)sides[i].x, (int)sides[i].y)[0] == 255);
  assert(Pixel(pixels, 32, 32)[3] == 0);
  free(pixels);
}

// The host composites the control as straight alpha, so a pixel the outline's
// anti-aliased outer edge only partly covers keeps the edge's colour and
// carries the coverage in its alpha alone. Premultiplied output was darkened
// a second time by the host, which made edges look aliased and translucent
// colours faint.
static void testEdgesKeepTheirColourInStraightAlpha(id<MTLDevice> device, id<MTLLibrary> library) {
  TextControlBox box = Box();
  box.edgeWidth = 2.6f;
  box.edgeColour = (simd_float4){1, 1, 1, 0.5f};
  uint8_t *pixels = DrawBox(device, library, box);
  int partial = 0;
  for (int y = 0; y < 16; y++) {
    const uint8_t *p = Pixel(pixels, 32, y);
    if (p[3] == 0 || p[3] >= 127) continue;
    assert(p[0] == 255 && p[1] == 255 && p[2] == 255);
    partial++;
  }
  assert(partial > 0);
  free(pixels);
}

int main(int argc, const char *argv[]) {
  @autoreleasepool {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device) {
      puts("ControlShaderTests skipped: no Metal device");
      return 0;
    }
    assert(argc == 2);
    id<MTLLibrary> library = [device newLibraryWithURL:[NSURL fileURLWithPath:@(argv[1])] error:NULL];
    assert(library);
    testCornersAreNoDarkerThanSides(device, library);
    testLineReachesTheCorners(device, library);
    testRoundedCornersFollowTheArc(device, library);
    testTurnedBoxKeepsItsSides(device, library);
    testEdgesKeepTheirColourInStraightAlpha(device, library);
  }
  puts("ControlShaderTests passed");
  return 0;
}
