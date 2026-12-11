/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TextRaster.h"

#import <assert.h>
#import <stdio.h>
#import <stdlib.h>
#import <string.h>

typedef struct {
  size_t left, right, lowRow, highRow; // Rows counted up from the buffer's first row.
  BOOL empty;
} Ink;

static uint8_t *Rasterize(NSString *text, CGRect image, CGRect tile) {
  size_t bytesPerRow = (size_t)CGRectGetWidth(tile) * 4;
  uint8_t *pixels = malloc(bytesPerRow * (size_t)CGRectGetHeight(tile));
  memset(pixels, 0xAB, bytesPerRow * (size_t)CGRectGetHeight(tile));
  assert(TextRasterizeTile(text, image, tile, pixels, bytesPerRow));
  return pixels;
}

static Ink InkBounds(const uint8_t *pixels, size_t width, size_t height) {
  Ink ink = {width, 0, height, 0, YES};
  for (size_t y = 0; y < height; y++)
    for (size_t x = 0; x < width; x++) {
      if (!pixels[(y * width + x) * 4 + 3]) continue;
      ink.empty = NO;
      if (x < ink.left) ink.left = x;
      if (x > ink.right) ink.right = x;
      if (y < ink.lowRow) ink.lowRow = y;
      if (y > ink.highRow) ink.highRow = y;
    }
  return ink;
}

// A frame that does not start at the origin, so tile offsets are exercised.
static const CGRect Frame = {{-960, -540}, {1920, 1080}};

static void testTextIsCentred(void) {
  uint8_t *pixels = Rasterize(@"Text", Frame, Frame);
  Ink ink = InkBounds(pixels, 1920, 1080);
  assert(!ink.empty);
  double centreX = (ink.left + ink.right) / 2.0, centreY = (ink.lowRow + ink.highRow) / 2.0;
  assert(centreX > 940 && centreX < 980);
  assert(centreY > 520 && centreY < 560);
  // Roughly a tenth of the frame tall: the cap height of a 108 pixel face.
  assert(ink.highRow - ink.lowRow > 50 && ink.highRow - ink.lowRow < 110);
  free(pixels);
}

// The host may split a frame into tiles; drawn one by one and put back
// together they must match the frame drawn whole.
static void testTilesJoinIntoTheWholeFrame(void) {
  uint8_t *whole = Rasterize(@"Text\nacross two lines", Frame, Frame);
  size_t bytesPerRow = 1920 * 4;
  const CGFloat bands[] = {-540, -317, -11, 0, 263, 540};
  for (size_t i = 0; i + 1 < sizeof(bands) / sizeof(bands[0]); i++) {
    CGRect tile = CGRectMake(-960, bands[i], 1920, bands[i + 1] - bands[i]);
    uint8_t *part = Rasterize(@"Text\nacross two lines", Frame, tile);
    // The buffer's first row is the tile's bottom, this far above the frame's bottom.
    size_t firstRow = (size_t)(bands[i] + 540);
    assert(!memcmp(part, whole + firstRow * bytesPerRow, bytesPerRow * (size_t)CGRectGetHeight(tile)));
    free(part);
  }
  free(whole);
}

// A half-resolution preview must show the same picture at half the size.
static void testTypeScalesWithPreviewResolution(void) {
  uint8_t *full = Rasterize(@"Text", Frame, Frame);
  CGRect half = CGRectMake(-480, -270, 960, 540);
  uint8_t *reduced = Rasterize(@"Text", half, half);
  Ink a = InkBounds(full, 1920, 1080), b = InkBounds(reduced, 960, 540);
  double ratio = (double)(b.right - b.left) / (double)(a.right - a.left);
  assert(ratio > 0.47 && ratio < 0.53);
  free(full);
  free(reduced);
}

static void testEmptyTextClearsTheTile(void) {
  uint8_t *pixels = Rasterize(@"", Frame, CGRectMake(-960, -540, 1920, 64));
  for (size_t i = 0; i < 1920 * 64 * 4; i++) assert(!pixels[i]);
  free(pixels);
}

// FxPlug textures start at the bottom row, so the first line of text, at the
// top of the frame, belongs in the later rows. Upside-down text in the host
// came from storing the top row first.
static void testFirstLineIsAtTheTop(void) {
  uint8_t *pixels = Rasterize(@"Text\nacross two lines", Frame, Frame);
  Ink upper = InkBounds(pixels + 540 * 1920 * 4, 1920, 540), lower = InkBounds(pixels, 1920, 540);
  assert(!upper.empty && !lower.empty);
  // "Text" is the narrower line.
  assert(upper.right - upper.left < lower.right - lower.left);
  free(pixels);
}

int main(void) {
  @autoreleasepool {
    testTextIsCentred();
    testTilesJoinIntoTheWholeFrame();
    testFirstLineIsAtTheTop();
    testTypeScalesWithPreviewResolution();
    testEmptyTextClearsTheTile();
  }
  puts("RasterTests passed");
  return 0;
}
