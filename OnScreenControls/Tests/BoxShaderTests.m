/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import <Metal/Metal.h>

#import <assert.h>
#import <stdio.h>
#import <stdlib.h>
#import <string.h>

#import "OSCBoxDrawing.h"
#import "RSMetal.h"

static const int TargetSize = 64;
static RSMetal *Metal;

static id<MTLTexture> Target(void) {
  MTLTextureDescriptor *target = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
                                                                                   width:TargetSize
                                                                                  height:TargetSize
                                                                               mipmapped:NO];
  target.usage = MTLTextureUsageRenderTarget;
  target.storageMode = MTLStorageModeShared;
  return [Metal.device newTextureWithDescriptor:target];
}

static uint8_t *ReadBack(id<MTLTexture> texture) {
  uint8_t *pixels = malloc(TargetSize * TargetSize * 4);
  [texture getBytes:pixels
        bytesPerRow:TargetSize * 4
         fromRegion:MTLRegionMake2D(0, 0, TargetSize, TargetSize)
        mipmapLevel:0];
  return pixels;
}

// Draws box outlines through the control's own pass and reads them back,
// first row first, which is canvas y = 0 as in the host.
static uint8_t *DrawBoxes(const OSCBoxShape *boxes, NSUInteger count) {
  id<MTLTexture> texture = Target();
  assert(OSCDrawBoxes(Metal, texture, boxes, count));
  return ReadBack(texture);
}

static uint8_t *DrawBox(OSCBoxShape box) {
  return DrawBoxes(&box, 1);
}

static const uint8_t *Pixel(const uint8_t *pixels, int x, int y) {
  return pixels + (y * TargetSize + x) * 4;
}

static OSCBoxShape Box(void) {
  return (OSCBoxShape){
      .corners = {{16, 16}, {48, 16}, {48, 48}, {16, 48}},
      .lineWidth = 2,
      .edgeWidth = 2,
      .lineColour = {1, 1, 1, 1},
      .edgeColour = {0, 0, 0, 0.45f},
  };
}

// The dark edge is one band: a pixel off a corner is no darker than one off the
// middle of a side. Overlapping translucent strokes doubled it at the corners.
static void testCornersAreNoDarkerThanSides(void) {
  uint8_t *pixels = DrawBox(Box());
  uint8_t side = Pixel(pixels, 32, 14)[3], corner = Pixel(pixels, 14, 14)[3];
  assert(side > 100 && side < 125); // 0.45 of 255
  assert(corner <= side + 1);
  free(pixels);
}

// The line runs unbroken through the corners in the line colour.
static void testLineReachesTheCorners(void) {
  uint8_t *pixels = DrawBox(Box());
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
static void testRoundedCornersFollowTheArc(void) {
  OSCBoxShape box = Box();
  box.cornerRadius = 6;
  uint8_t *pixels = DrawBox(box);
  // The arc's centre is 6 in from the corner; at 45 degrees the line is near (17.5, 17.5).
  assert(Pixel(pixels, 17, 17)[0] == 255);
  assert(Pixel(pixels, 16, 16)[0] < 128);
  assert(Pixel(pixels, 32, 16)[0] == 255 && Pixel(pixels, 16, 32)[0] == 255);
  free(pixels);
}

// A box the host has turned is measured in its own axes, so the line sits on
// its turned sides.
static void testTurnedBoxKeepsItsSides(void) {
  const float c = cosf(M_PI / 6), s = sinf(M_PI / 6);
  const simd_float2 centre = {32, 32}, across = {12 * c, 12 * s}, up = {-8 * s, 8 * c};
  OSCBoxShape box = Box();
  box.corners[0] = centre - across - up;
  box.corners[1] = centre + across - up;
  box.corners[2] = centre + across + up;
  box.corners[3] = centre - across + up;
  box.cornerRadius = 3;
  uint8_t *pixels = DrawBox(box);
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
static void testEdgesKeepTheirColourInStraightAlpha(void) {
  OSCBoxShape box = Box();
  box.edgeWidth = 2.6f;
  box.edgeColour = (simd_float4){1, 1, 1, 0.5f};
  uint8_t *pixels = DrawBox(box);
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

// Several boxes draw in one pass, each on its own; none at all leaves the
// control clear, whatever it held before.
static void testBoxesDrawTogetherAndNoneClears(void) {
  OSCBoxShape boxes[2] = {Box(), Box()};
  for (int c = 0; c < 4; ++c) boxes[1].corners[c] += (simd_float2){0, -12};
  boxes[1].lineColour = (simd_float4){1, 0, 0, 1};
  uint8_t *pixels = DrawBoxes(boxes, 2);
  assert(Pixel(pixels, 32, 48)[1] == 255); // the first box's top, white
  assert(Pixel(pixels, 32, 4)[0] == 255 && Pixel(pixels, 32, 4)[1] == 0); // the second box's bottom, red
  free(pixels);

  id<MTLTexture> texture = Target();
  uint8_t *stale = malloc(TargetSize * TargetSize * 4);
  memset(stale, 0x77, TargetSize * TargetSize * 4);
  [texture replaceRegion:MTLRegionMake2D(0, 0, TargetSize, TargetSize) mipmapLevel:0 withBytes:stale bytesPerRow:TargetSize * 4];
  free(stale);
  assert(OSCDrawBoxes(Metal, texture, NULL, 0));
  uint8_t *cleared = ReadBack(texture);
  for (int i = 0; i < TargetSize * TargetSize * 4; i++) assert(!cleared[i]);
  free(cleared);
}

int main(int argc, const char *argv[]) {
  @autoreleasepool {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device) {
      puts("BoxShaderTests skipped: no Metal device");
      return 0;
    }
    assert(argc == 2);
    id<MTLLibrary> library = [device newLibraryWithURL:[NSURL fileURLWithPath:@(argv[1])] error:NULL];
    Metal = library ? [[RSMetal alloc] initWithDevice:device library:library] : nil;
    assert(Metal);
    testCornersAreNoDarkerThanSides();
    testLineReachesTheCorners();
    testRoundedCornersFollowTheArc();
    testTurnedBoxKeepsItsSides();
    testEdgesKeepTheirColourInStraightAlpha();
    testBoxesDrawTogetherAndNoneClears();
  }
  puts("BoxShaderTests passed");
  return 0;
}
