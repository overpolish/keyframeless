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
      .haloWidth = 2,
      .lineColour = {1, 1, 1, 1},
      .haloColour = {0, 0, 0, 0.45f},
  };
}

// The halo is one band: a pixel off a corner is no darker than one off the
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

// Hovered, the box wears a band beyond its line in the colour it is given,
// round the corners too; inside the box, over the text, nothing changes.
// Without the hover there is no band.
static void testHoverBandReachesOutwardsOnly(id<MTLDevice> device, id<MTLLibrary> library) {
  TextControlBox box = Box();
  box.hoverWidth = 8;
  box.hoverColour = (simd_float4){1, 1, 1, 0.24f};
  uint8_t *hovered = DrawBox(device, library, box);
  const uint8_t *side = Pixel(hovered, 32, 9), *corner = Pixel(hovered, 10, 10);
  assert(side[3] > 55 && side[3] < 67 && side[0] == 255); // 0.24 of 255, straight white
  assert(abs((int)corner[3] - (int)side[3]) <= 1);
  assert(Pixel(hovered, 32, 22)[3] == 0 && Pixel(hovered, 32, 2)[3] == 0);
  free(hovered);

  uint8_t *plain = DrawBox(device, library, Box());
  assert(Pixel(plain, 32, 9)[3] == 0 && Pixel(plain, 10, 10)[3] == 0);
  free(plain);
}

// The host composites the control as straight alpha, so a pixel the band's
// anti-aliased edge only partly covers keeps the band's colour and carries
// the coverage in its alpha alone. Premultiplied output was darkened a second
// time by the host, which made the edge look aliased and the band faint.
static void testEdgesKeepTheirColourInStraightAlpha(id<MTLDevice> device, id<MTLLibrary> library) {
  TextControlBox box = Box();
  box.hoverWidth = 7.6f;
  box.hoverColour = (simd_float4){1, 1, 1, 0.5f};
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
    testHoverBandReachesOutwardsOnly(device, library);
    testEdgesKeepTheirColourInStraightAlpha(device, library);
  }
  puts("ControlShaderTests passed");
  return 0;
}
