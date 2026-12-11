/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "RenderSupport.h"

#import <assert.h>
#import <math.h>
#import <stdio.h>
#import <stdlib.h>
#import <string.h>

static const NSUInteger TargetWidth = 32, TargetHeight = 24;

static id<MTLTexture> Target(id<MTLDevice> device, MTLPixelFormat format) {
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format
                                                                                       width:TargetWidth
                                                                                      height:TargetHeight
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageRenderTarget;
  descriptor.storageMode = MTLStorageModeShared;
  return [device newTextureWithDescriptor:descriptor];
}

// A 4x3 mask whose coverage encodes each pixel's column and row, so a pixel
// landing in the wrong place shows which one it was.
static uint8_t *Pattern(void) {
  uint8_t *coverage = malloc(4 * 3);
  for (int y = 0; y < 3; y++)
    for (int x = 0; x < 4; x++) coverage[y * 4 + x] = (uint8_t)(40 + x * 50 + y * 10);
  return coverage;
}

static RSMask PatternMask(const uint8_t *coverage) {
  return (RSMask){coverage, 4, 3, 4};
}

// One layer through the layered pass.
static BOOL DrawOne(RSMetal *metal, id<MTLTexture> target, RSMask mask, simd_uint2 origin, simd_float4 colour) {
  RSMaskLayer layer = {mask, origin, colour};
  return RSDrawMasks(metal, target, &layer, 1, @"Test");
}

static BOOL Near(double value, double expected) {
  return fabs(value - expected) <= 1.0;
}

// The mask lands with its first row at `origin`'s row and its first column at
// `origin`'s column, filled with the colour in proportion to its coverage;
// everything else is cleared, including what the target held before.
static void testMaskLandsAtItsOrigin(RSMetal *metal) {
  id<MTLTexture> target = Target(metal.device, MTLPixelFormatRGBA8Unorm);
  uint8_t *stale = malloc(TargetWidth * TargetHeight * 4);
  memset(stale, 0x77, TargetWidth * TargetHeight * 4);
  [target replaceRegion:MTLRegionMake2D(0, 0, TargetWidth, TargetHeight)
            mipmapLevel:0
              withBytes:stale
            bytesPerRow:TargetWidth * 4];
  free(stale);
  uint8_t *coverage = Pattern();
  simd_float4 orange = {1, 0.5, 0.25, 1};
  assert(DrawOne(metal, target, PatternMask(coverage), (simd_uint2){10, 5}, orange));
  uint8_t *pixels = malloc(TargetWidth * TargetHeight * 4);
  [target getBytes:pixels bytesPerRow:TargetWidth * 4 fromRegion:MTLRegionMake2D(0, 0, TargetWidth, TargetHeight) mipmapLevel:0];
  for (NSUInteger y = 0; y < TargetHeight; y++)
    for (NSUInteger x = 0; x < TargetWidth; x++) {
      const uint8_t *p = pixels + (y * TargetWidth + x) * 4;
      BOOL inside = x >= 10 && x < 14 && y >= 5 && y < 8;
      if (inside) {
        double c = coverage[(y - 5) * 4 + (x - 10)];
        assert(p[0] == c && Near(p[1], c * 0.5) && Near(p[2], c * 0.25) && p[3] == c);
      } else {
        assert(!p[0] && !p[1] && !p[2] && !p[3]);
      }
    }
  free(pixels);
  free(coverage);
}

// The colour's alpha scales coverage, and the output is premultiplied: a
// half-transparent colour gives half the alpha and half the colour.
static void testColourAlphaIsPremultiplied(RSMetal *metal) {
  id<MTLTexture> target = Target(metal.device, MTLPixelFormatRGBA8Unorm);
  const uint8_t full[1] = {255};
  assert(DrawOne(metal, target, (RSMask){full, 1, 1, 1}, (simd_uint2){0, 0}, (simd_float4){0.8, 0.4, 0, 0.5}));
  uint8_t pixel[4];
  [target getBytes:pixel bytesPerRow:TargetWidth * 4 fromRegion:MTLRegionMake2D(0, 0, 1, 1) mipmapLevel:0];
  assert(Near(pixel[0], 102) && Near(pixel[1], 51) && !pixel[2] && Near(pixel[3], 127.5));
}

// The host picks the output format; a half-float target gets the same picture.
static void testAnyOutputFormat(RSMetal *metal) {
  id<MTLTexture> target = Target(metal.device, MTLPixelFormatRGBA16Float);
  uint8_t *coverage = Pattern();
  assert(DrawOne(metal, target, PatternMask(coverage), (simd_uint2){0, 0}, (simd_float4){1, 1, 1, 1}));
  __fp16 pixel[4];
  [target getBytes:pixel bytesPerRow:TargetWidth * 8 fromRegion:MTLRegionMake2D(3, 2, 1, 1) mipmapLevel:0];
  double expected = coverage[2 * 4 + 3] / 255.0;
  assert(fabs(pixel[0] - expected) < 0.005 && fabs(pixel[3] - expected) < 0.005);
  free(coverage);
}

// A mask reaching past the target is cut at its edge rather than failing, and
// one with no pixels only clears.
static void testEdgesAndEmptyMasks(RSMetal *metal) {
  id<MTLTexture> target = Target(metal.device, MTLPixelFormatRGBA8Unorm);
  uint8_t *coverage = Pattern();
  assert(DrawOne(metal, target, PatternMask(coverage), (simd_uint2){30, 22}, (simd_float4){1, 1, 1, 1}));
  uint8_t corner[4];
  [target getBytes:corner bytesPerRow:TargetWidth * 4 fromRegion:MTLRegionMake2D(31, 23, 1, 1) mipmapLevel:0];
  assert(corner[3] == coverage[1 * 4 + 1]);
  assert(DrawOne(metal, target, (RSMask){NULL, 0, 0, 0}, (simd_uint2){0, 0}, (simd_float4){1, 1, 1, 1}));
  [target getBytes:corner bytesPerRow:TargetWidth * 4 fromRegion:MTLRegionMake2D(31, 23, 1, 1) mipmapLevel:0];
  assert(!corner[3]);
  free(coverage);
}

// Layers draw in order, each over the ones before: half-transparent blue over
// opaque red gives half of each, and the red shows alone where only it falls.
static void testLayersDrawOverEachOther(RSMetal *metal) {
  id<MTLTexture> target = Target(metal.device, MTLPixelFormatRGBA8Unorm);
  const uint8_t full[4] = {255, 255, 255, 255};
  RSMaskLayer layers[2] = {
      {(RSMask){full, 2, 2, 2}, (simd_uint2){0, 0}, (simd_float4){1, 0, 0, 1}},
      {(RSMask){full, 1, 1, 1}, (simd_uint2){1, 1}, (simd_float4){0, 0, 1, 0.5}},
  };
  assert(RSDrawMasks(metal, target, layers, 2, @"Test"));
  uint8_t pixels[2 * 4];
  [target getBytes:pixels bytesPerRow:TargetWidth * 4 fromRegion:MTLRegionMake2D(0, 1, 2, 1) mipmapLevel:0];
  assert(pixels[0] == 255 && !pixels[2] && pixels[3] == 255);
  assert(Near(pixels[4], 127.5) && Near(pixels[6], 127.5) && pixels[7] == 255);
  assert(RSDrawMasks(metal, target, NULL, 0, @"Test"));
  [target getBytes:pixels bytesPerRow:TargetWidth * 4 fromRegion:MTLRegionMake2D(0, 1, 2, 1) mipmapLevel:0];
  assert(!pixels[3] && !pixels[7]);
}

static void testPipelinesAreBuiltOnce(RSMetal *metal) {
  id first = [metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"RSMaskFragment" format:MTLPixelFormatBGRA8Unorm];
  id second = [metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"RSMaskFragment" format:MTLPixelFormatBGRA8Unorm];
  assert(first && first == second);
  assert(![metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"Missing" format:MTLPixelFormatBGRA8Unorm]);
  id blending = [metal blendingPipelineWithVertex:@"RSFullScreenVertex"
                                         fragment:@"RSMaskFragment"
                                           format:MTLPixelFormatBGRA8Unorm];
  assert(blending && blending != first);
}

int main(int argc, const char *argv[]) {
  @autoreleasepool {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device) {
      puts("RenderSupportTests skipped: no Metal device");
      return 0;
    }
    assert(argc == 2);
    id<MTLLibrary> library = [device newLibraryWithURL:[NSURL fileURLWithPath:@(argv[1])] error:NULL];
    RSMetal *metal = [[RSMetal alloc] initWithDevice:device library:library];
    assert(metal);
    testMaskLandsAtItsOrigin(metal);
    testColourAlphaIsPremultiplied(metal);
    testAnyOutputFormat(metal);
    testEdgesAndEmptyMasks(metal);
    testLayersDrawOverEachOther(metal);
    testPipelinesAreBuiltOnce(metal);
  }
  puts("RenderSupportTests passed");
  return 0;
}
