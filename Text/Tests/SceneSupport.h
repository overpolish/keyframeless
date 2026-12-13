/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Scenes and renders for the suites that draw: a state in a look at a moment,
// rendered through the layers on the GPU for a frame of Frame's
// full-resolution size, read back bottom row first like FxPlug's textures.
#pragma once
#import "TestSupport.h"
#import "TextChain.h"
#import "TextPreview.h"
#import "TextShaderLibrary.h"

// The GPU with RenderSupport's shaders compiled by the runner, and the
// bundled shaders from the source tree, for every render and preview.
static inline RSMetal *TestMetal(void) {
  static RSMetal *metal;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    [TextShaderLibrary useDirectory:[NSURL fileURLWithPath:@(getenv("KF_SHADERS"))]];
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    assert(device);
    id<MTLLibrary> library = [device newLibraryWithURL:[NSURL fileURLWithPath:@(getenv("KF_METALLIB"))] error:NULL];
    metal = [[RSMetal alloc] initWithDevice:device library:library];
    assert(metal);
    TextPreviewUseMetal(metal);
  });
  return metal;
}

static inline TextState *MakeState(NSString *text, TextStyle *style, TextPlacement placement, TextLook *look,
                                   TextTiming timing) {
  TestMetal();
  return [[TextState alloc] initWithText:text style:style placement:placement look:look timing:timing];
}

static inline TextScene *MakeScene(NSString *text, TextStyle *style, TextPlacement placement) {
  return [TextScene sceneWithState:MakeState(text, style, placement, [TextLook plain], TextTimingStill)
                             frame:Frame.size];
}

// `tile` of a frame rendered as `image`, as premultiplied linear RGBA
// floats, four a pixel, first row the tile's bottom.
static inline float *Render(TextScene *scene, CGRect image, CGRect tile) {
  RSMetal *metal = TestMetal();
  size_t width = (size_t)CGRectGetWidth(tile), height = (size_t)CGRectGetHeight(tile);
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Float
                                                                                       width:width
                                                                                      height:height
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageRenderTarget;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> output = [metal.device newTextureWithDescriptor:descriptor];
  assert(TextRenderScene(scene, Frame.size, image, tile, metal, output, nil, NULL));
  float *pixels = malloc(width * height * 4 * sizeof(float));
  [output getBytes:pixels bytesPerRow:width * 4 * sizeof(float) fromRegion:MTLRegionMake2D(0, 0, width, height) mipmapLevel:0];
  return pixels;
}

// How much of each pixel the render covers, a byte a pixel.
static inline uint8_t *Paint(TextScene *scene, CGRect image, CGRect tile) {
  size_t count = (size_t)CGRectGetWidth(tile) * (size_t)CGRectGetHeight(tile);
  float *pixels = Render(scene, image, tile);
  uint8_t *coverage = malloc(count);
  for (size_t i = 0; i < count; ++i) coverage[i] = (uint8_t)lroundf(fminf(fmaxf(pixels[i * 4 + 3], 0), 1) * 255);
  free(pixels);
  return coverage;
}

// Where `scene` inks a 1920 by 1080 frame.
static inline Ink SceneInk(TextScene *scene) {
  uint8_t *coverage = Paint(scene, Frame, Frame);
  Ink ink = InkBounds(coverage, 1920, 1080);
  free(coverage);
  return ink;
}

// The premultiplied colour at frame pixel (x, y) of a whole-frame render.
static inline simd_float4 PixelAt(const float *pixels, int x, int y) {
  const float *pixel = pixels + ((size_t)y * 1920 + (size_t)x) * 4;
  return (simd_float4){pixel[0], pixel[1], pixel[2], pixel[3]};
}
