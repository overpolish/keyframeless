/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "RenderSupport.h"

#import <assert.h>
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

// A 4x3 raster: each pixel's red and green encode its column and row, so a
// pixel landing in the wrong place shows which one it was.
static uint8_t *Pattern(void) {
  uint8_t *pixels = malloc(4 * 3 * 4);
  for (int y = 0; y < 3; y++)
    for (int x = 0; x < 4; x++) {
      uint8_t *p = pixels + (y * 4 + x) * 4;
      p[0] = (uint8_t)(40 + x * 50);
      p[1] = (uint8_t)(40 + y * 50);
      p[2] = 0;
      p[3] = 255;
    }
  return pixels;
}

// The raster lands with its first row at `origin`'s row and its first column
// at `origin`'s column, untouched; everything else is cleared, including what
// the target held before.
static void testRasterLandsAtItsOrigin(RSMetal *metal) {
  id<MTLTexture> target = Target(metal.device, MTLPixelFormatRGBA8Unorm);
  uint8_t *stale = malloc(TargetWidth * TargetHeight * 4);
  memset(stale, 0x77, TargetWidth * TargetHeight * 4);
  [target replaceRegion:MTLRegionMake2D(0, 0, TargetWidth, TargetHeight)
            mipmapLevel:0
              withBytes:stale
            bytesPerRow:TargetWidth * 4];
  free(stale);
  uint8_t *pattern = Pattern();
  assert(RSDrawRaster(metal, target, (RSRaster){pattern, 4, 3, 16}, (simd_uint2){10, 5}, @"Test"));
  uint8_t *pixels = malloc(TargetWidth * TargetHeight * 4);
  [target getBytes:pixels bytesPerRow:TargetWidth * 4 fromRegion:MTLRegionMake2D(0, 0, TargetWidth, TargetHeight) mipmapLevel:0];
  for (NSUInteger y = 0; y < TargetHeight; y++)
    for (NSUInteger x = 0; x < TargetWidth; x++) {
      const uint8_t *p = pixels + (y * TargetWidth + x) * 4;
      BOOL inside = x >= 10 && x < 14 && y >= 5 && y < 8;
      if (inside) assert(!memcmp(p, pattern + ((y - 5) * 4 + (x - 10)) * 4, 4));
      else assert(!p[0] && !p[1] && !p[2] && !p[3]);
    }
  free(pixels);
  free(pattern);
}

// The host picks the output format; a half-float target gets the same picture.
static void testAnyOutputFormat(RSMetal *metal) {
  id<MTLTexture> target = Target(metal.device, MTLPixelFormatRGBA16Float);
  uint8_t *pattern = Pattern();
  assert(RSDrawRaster(metal, target, (RSRaster){pattern, 4, 3, 16}, (simd_uint2){0, 0}, @"Test"));
  __fp16 pixel[4];
  [target getBytes:pixel bytesPerRow:TargetWidth * 8 fromRegion:MTLRegionMake2D(3, 2, 1, 1) mipmapLevel:0];
  assert(pixel[0] > 0.74 && pixel[0] < 0.76 && pixel[1] > 0.54 && pixel[1] < 0.56 && pixel[3] == 1);
  free(pattern);
}

// A raster reaching past the target is cut at its edge rather than failing,
// and one with no pixels only clears.
static void testEdgesAndEmptyRasters(RSMetal *metal) {
  id<MTLTexture> target = Target(metal.device, MTLPixelFormatRGBA8Unorm);
  uint8_t *pattern = Pattern();
  assert(RSDrawRaster(metal, target, (RSRaster){pattern, 4, 3, 16}, (simd_uint2){30, 22}, @"Test"));
  uint8_t corner[4];
  [target getBytes:corner bytesPerRow:TargetWidth * 4 fromRegion:MTLRegionMake2D(31, 23, 1, 1) mipmapLevel:0];
  assert(!memcmp(corner, pattern + (1 * 4 + 1) * 4, 4));
  assert(RSDrawRaster(metal, target, (RSRaster){NULL, 0, 0, 0}, (simd_uint2){0, 0}, @"Test"));
  [target getBytes:corner bytesPerRow:TargetWidth * 4 fromRegion:MTLRegionMake2D(31, 23, 1, 1) mipmapLevel:0];
  assert(!corner[3]);
  free(pattern);
}

static void testPipelinesAreBuiltOnce(RSMetal *metal) {
  id first = [metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"RSRasterFragment" format:MTLPixelFormatBGRA8Unorm];
  id second = [metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"RSRasterFragment" format:MTLPixelFormatBGRA8Unorm];
  assert(first && first == second);
  assert(![metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"Missing" format:MTLPixelFormatBGRA8Unorm]);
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
    testRasterLandsAtItsOrigin(metal);
    testAnyOutputFormat(metal);
    testEdgesAndEmptyRasters(metal);
    testPipelinesAreBuiltOnce(metal);
  }
  puts("RenderSupportTests passed");
  return 0;
}
