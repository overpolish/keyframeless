/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The package's passes on the GPU: distance fields measured from coverage,
// copies into any output format, pictures averaged, differences counted, and
// pipelines built once.
#import "RenderSupport.h"

#import <assert.h>
#import <math.h>
#import <stdio.h>
#import <unistd.h>

enum { Width = 32, Height = 24 };

static id<MTLTexture> SharedTexture(id<MTLDevice> device, MTLPixelFormat format, MTLTextureUsage usage) {
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format
                                                                                       width:Width
                                                                                      height:Height
                                                                                   mipmapped:NO];
  descriptor.usage = usage;
  descriptor.storageMode = MTLStorageModeShared;
  return [device newTextureWithDescriptor:descriptor];
}

static BOOL Near(double value, double expected, double tolerance) {
  return fabs(value - expected) <= tolerance;
}

static void Run(RSMetal *metal, BOOL (^encode)(id<MTLCommandBuffer> commands)) {
  id<MTLCommandBuffer> commands = [metal.queue commandBuffer];
  assert(encode(commands));
  [commands commit];
  [commands waitUntilCompleted];
  assert(commands.status == MTLCommandBufferStatusCompleted);
}

// Each channel measures its own shape: 0 inside, less than half a pixel on a
// partly covered pixel, the distance from the nearest covered centre less
// half a pixel beyond, and `reach` past that or with no shape at all; each
// pixel also takes the value at its nearest shape pixel.
static void testDistanceFieldsMeasureEachChannel(RSMetal *metal) {
  id<MTLTexture> coverage = SharedTexture(metal.device, MTLPixelFormatRGBA8Unorm, MTLTextureUsageShaderRead);
  uint8_t pixels[Height][Width][4] = {{{0}}};
  pixels[10][10][0] = 255;
  pixels[20][5][0] = 64;
  pixels[5][20][1] = 128;
  [coverage replaceRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0 withBytes:pixels bytesPerRow:Width * 4];
  id<MTLTexture> values = SharedTexture(metal.device, MTLPixelFormatRGBA8Unorm, MTLTextureUsageShaderRead);
  uint8_t marks[Height][Width][4] = {{{0}}};
  marks[10][10][0] = 51;
  marks[5][20][1] = 204;
  [values replaceRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0 withBytes:marks bytesPerRow:Width * 4];
  id<MTLTexture> field = SharedTexture(metal.device, MTLPixelFormatRGBA32Float, MTLTextureUsageShaderWrite);
  Run(metal, ^BOOL(id<MTLCommandBuffer> commands) {
    return RSEncodeDistanceField(metal, commands, coverage, values, (simd_uint2){0, 1}, 8, field);
  });
  float distances[Height][Width][4];
  [field getBytes:distances bytesPerRow:Width * 16 fromRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0];
  assert(distances[10][10][0] == 0 && Near(distances[14][13][0], 4.5, 1e-4) && Near(distances[14][13][1], 0.2, 1e-3));
  assert(Near(distances[20][5][0], 0.5 - 64 / 255.0, 1e-3) && distances[23][31][0] == 8);
  assert(distances[5][20][2] == 0 && Near(distances[8][20][2], 2.5, 1e-4) && Near(distances[8][20][3], 0.8, 1e-3));
  assert(distances[10][10][2] > 4);
  id<MTLTexture> empty = SharedTexture(metal.device, MTLPixelFormatRGBA8Unorm, MTLTextureUsageShaderRead);
  Run(metal, ^BOOL(id<MTLCommandBuffer> commands) {
    return RSEncodeDistanceField(metal, commands, empty, empty, (simd_uint2){2, 3}, 6, field);
  });
  [field getBytes:distances bytesPerRow:Width * 16 fromRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0];
  assert(distances[0][0][0] == 6 && distances[12][16][2] == 6 && distances[12][16][1] == 0);
  assert(!RSEncodeDistanceField(metal, [metal.queue commandBuffer], coverage, values, (simd_uint2){0, 4}, 6, field));
}

// A copy lands pixel for pixel in a float output and an sRGB-format one; a
// plain byte output takes the linear values encoded with the sRGB curve.
static void testCopiesLandInAnyFormat(RSMetal *metal) {
  id<MTLTexture> source = SharedTexture(metal.device, MTLPixelFormatRGBA32Float, MTLTextureUsageShaderRead);
  float values[Height][Width][4];
  for (NSUInteger y = 0; y < Height; ++y)
    for (NSUInteger x = 0; x < Width; ++x) {
      values[y][x][0] = x / (float)Width;
      values[y][x][1] = y / (float)Height;
      values[y][x][2] = 0.25f;
      values[y][x][3] = 1;
    }
  [source replaceRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0 withBytes:values bytesPerRow:Width * 16];
  id<MTLTexture> bytes = SharedTexture(metal.device, MTLPixelFormatRGBA8Unorm, MTLTextureUsageRenderTarget);
  id<MTLTexture> floats = SharedTexture(metal.device, MTLPixelFormatRGBA16Float, MTLTextureUsageRenderTarget);
  Run(metal, ^BOOL(id<MTLCommandBuffer> commands) {
    return RSEncodeCopy(metal, commands, source, bytes, (simd_uint2){0, 0}) &&
           RSEncodeCopy(metal, commands, source, floats, (simd_uint2){0, 0});
  });
  uint8_t copied[Height][Width][4];
  [bytes getBytes:copied bytesPerRow:Width * 4 fromRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0];
  // Linear 0.5 encodes to 188 and 0.25 to 137.
  assert(Near(copied[5][16][0], 188, 1) && Near(copied[12][3][1], 188, 1) && Near(copied[0][0][2], 137, 1));
  assert(RSCopyEncodesSRGB(MTLPixelFormatBGRA8Unorm) && !RSCopyEncodesSRGB(MTLPixelFormatRGBA16Float) &&
         !RSCopyEncodesSRGB(MTLPixelFormatBGRA8Unorm_sRGB));
  __fp16 halves[Height][Width][4];
  [floats getBytes:halves bytesPerRow:Width * 8 fromRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0];
  assert(Near(halves[23][31][0], 31 / 32.0, 1e-3) && Near(halves[23][31][1], 23 / 24.0, 1e-3));
}

// A smaller source copied in at an origin lands there pixel for pixel, and the
// rest of the destination is cleared, whatever it held.
static void testCopiesLandAtTheirOrigin(RSMetal *metal) {
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Float
                                                                                       width:8
                                                                                      height:4
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageShaderRead;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> source = [metal.device newTextureWithDescriptor:descriptor];
  float block[4][8][4];
  for (int y = 0; y < 4; ++y)
    for (int x = 0; x < 8; ++x) {
      block[y][x][0] = x / 8.0f;
      block[y][x][1] = y / 4.0f;
      block[y][x][2] = 0;
      block[y][x][3] = 1;
    }
  [source replaceRegion:MTLRegionMake2D(0, 0, 8, 4) mipmapLevel:0 withBytes:block bytesPerRow:8 * 16];
  id<MTLTexture> destination = SharedTexture(metal.device, MTLPixelFormatRGBA32Float, MTLTextureUsageRenderTarget);
  float full[Height][Width][4];
  for (int i = 0; i < Height * Width * 4; ++i) ((float *)full)[i] = 9;
  [destination replaceRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0 withBytes:full bytesPerRow:Width * 16];
  Run(metal, ^BOOL(id<MTLCommandBuffer> commands) {
    return RSEncodeCopy(metal, commands, source, destination, (simd_uint2){10, 5});
  });
  [destination getBytes:full bytesPerRow:Width * 16 fromRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0];
  assert(full[5][10][3] == 1 && full[5][10][0] == 0 && Near(full[8][17][0], 7 / 8.0, 1e-6) && Near(full[8][17][1], 0.75, 1e-6));
  assert(full[0][0][3] == 0 && full[4][10][3] == 0 && full[9][10][3] == 0 && full[5][18][3] == 0 && full[23][31][3] == 0);
}

// A scratch texture goes back once the commands it served complete and is
// handed out again for the same format and size, never for another, until the
// waiting ones are released.
static void testScratchTexturesAreReused(RSMetal *metal) {
  id<MTLCommandBuffer> first = [metal.queue commandBuffer];
  id<MTLTexture> texture = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:40 height:30 forCommands:first];
  id<MTLTexture> alongside = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:40 height:30 forCommands:first];
  assert(texture && alongside && texture != alongside);
  [first commit];
  [first waitUntilCompleted];
  // Completion handlers run just after the wait returns, on Metal's thread.
  id<MTLTexture> again = nil;
  for (int i = 0; i < 100; ++i) {
    id<MTLCommandBuffer> next = [metal.queue commandBuffer];
    again = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:40 height:30 forCommands:next];
    if (again == texture || again == alongside) break;
    usleep(10000);
  }
  assert(again == texture || again == alongside);
  id<MTLTexture> other = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:41 height:30
                                             forCommands:[metal.queue commandBuffer]];
  assert(other && other != texture && other != alongside && other.width == 41);
  // Once released, waiting textures are gone and new ones are made.
  id<MTLCommandBuffer> last = [metal.queue commandBuffer];
  id<MTLTexture> held = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:50 height:20 forCommands:last];
  [last commit];
  [last waitUntilCompleted];
  usleep(50000);
  [metal releaseScratchTextures];
  assert([metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:50 height:20
                             forCommands:[metal.queue commandBuffer]] != held);
}

// Pipelines are built once per function and format, blending ones apart, and
// a missing function builds none.
static void testPipelinesAreBuiltOnce(RSMetal *metal) {
  id first = [metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"RSCopyFragment" format:MTLPixelFormatBGRA8Unorm];
  id second = [metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"RSCopyFragment" format:MTLPixelFormatBGRA8Unorm];
  assert(first && first == second);
  assert(![metal pipelineWithVertex:@"RSFullScreenVertex" fragment:@"Missing" format:MTLPixelFormatBGRA8Unorm]);
  id blending = [metal blendingPipelineWithVertex:@"RSFullScreenVertex"
                                         fragment:@"RSCopyFragment"
                                           format:MTLPixelFormatBGRA8Unorm];
  assert(blending && blending != first);
  assert([metal computePipelineWithFunction:@"RSJumpFloodStep"] == [metal computePipelineWithFunction:@"RSJumpFloodStep"]);
  assert(![metal computePipelineWithFunction:@"Missing"]);
}

// Pictures added with a weight each average into the sum, the first
// replacing whatever the sum held.
static void testAccumulatedPicturesAverage(RSMetal *metal) {
  id<MTLTexture> sum = SharedTexture(metal.device, MTLPixelFormatRGBA16Float, MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite);
  __fp16 stale[Height][Width][4];
  for (NSUInteger y = 0; y < Height; ++y)
    for (NSUInteger x = 0; x < Width; ++x)
      for (int c = 0; c < 4; ++c) stale[y][x][c] = 9;
  [sum replaceRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0 withBytes:stale bytesPerRow:Width * 8];
  NSMutableArray<id<MTLTexture>> *pictures = [NSMutableArray array];
  const float levels[3] = {0.2f, 0.4f, 0.9f};
  for (int i = 0; i < 3; ++i) {
    id<MTLTexture> picture = SharedTexture(metal.device, MTLPixelFormatRGBA32Float, MTLTextureUsageShaderRead);
    float values[Height][Width][4];
    for (NSUInteger y = 0; y < Height; ++y)
      for (NSUInteger x = 0; x < Width; ++x)
        for (int c = 0; c < 4; ++c) values[y][x][c] = levels[i];
    [picture replaceRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0 withBytes:values bytesPerRow:Width * 16];
    [pictures addObject:picture];
  }
  Run(metal, ^BOOL(id<MTLCommandBuffer> commands) {
    BOOL encoded = YES;
    for (NSUInteger i = 0; i < pictures.count; ++i)
      encoded &= RSEncodeAccumulate(metal, commands, pictures[i], sum, 1.0f / 3, i == 0);
    return encoded;
  });
  __fp16 averaged[Height][Width][4];
  [sum getBytes:averaged bytesPerRow:Width * 8 fromRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0];
  assert(Near(averaged[0][0][0], 0.5, 2e-3) && Near(averaged[23][31][3], 0.5, 2e-3));
}

// Counting differences finds the pixels two pictures disagree on by more than
// the threshold, and none where they agree.
static void testDifferencesAreCounted(RSMetal *metal) {
  id<MTLTexture> a = SharedTexture(metal.device, MTLPixelFormatRGBA32Float, MTLTextureUsageShaderRead);
  id<MTLTexture> b = SharedTexture(metal.device, MTLPixelFormatRGBA32Float, MTLTextureUsageShaderRead);
  float values[Height][Width][4] = {{{0}}};
  [a replaceRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0 withBytes:values bytesPerRow:Width * 16];
  values[3][4][1] = 0.5f;
  values[10][20][3] = 0.2f;
  values[11][20][3] = 0.001f;
  [b replaceRegion:MTLRegionMake2D(0, 0, Width, Height) mipmapLevel:0 withBytes:values bytesPerRow:Width * 16];
  id<MTLBuffer> count = [metal.device newBufferWithLength:sizeof(uint32_t) options:MTLResourceStorageModeShared];
  *(uint32_t *)count.contents = 0;
  Run(metal, ^BOOL(id<MTLCommandBuffer> commands) {
    return RSEncodeCountDifferences(metal, commands, a, b, 0.01f, count) &&
           RSEncodeCountDifferences(metal, commands, a, a, 0.01f, count);
  });
  assert(*(uint32_t *)count.contents == 2);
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
    testDistanceFieldsMeasureEachChannel(metal);
    testCopiesLandInAnyFormat(metal);
    testCopiesLandAtTheirOrigin(metal);
    testScratchTexturesAreReused(metal);
    testPipelinesAreBuiltOnce(metal);
    testAccumulatedPicturesAverage(metal);
    testDifferencesAreCounted(metal);
  }
  puts("RenderSupportTests passed");
  return 0;
}
