/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TestSupport.h"
#import "TextRaster.h"

// Draws `layout` for a frame of Frame's full-resolution size rendered as `image`.
static uint8_t *Draw(TextLayout *layout, CGRect image, CGRect tile) {
  size_t bytesPerRow = (size_t)CGRectGetWidth(tile);
  uint8_t *pixels = malloc(bytesPerRow * (size_t)CGRectGetHeight(tile));
  memset(pixels, 0xAB, bytesPerRow * (size_t)CGRectGetHeight(tile));
  assert(TextRasterizeTile(layout, Frame.size, image, tile, pixels, bytesPerRow));
  return pixels;
}

static uint8_t *DrawText(NSString *text, CGRect image, CGRect tile) {
  return Draw(Layout(text, MakeStyle(@"Helvetica Neue", 108), At(Centre)), image, tile);
}

static void testTextIsCentred(void) {
  uint8_t *pixels = DrawText(@"Text", Frame, Frame);
  Ink ink = InkBounds(pixels, 1920, 1080);
  assert(!ink.empty);
  double centreX = (ink.left + ink.right) / 2.0, centreY = (ink.lowRow + ink.highRow) / 2.0;
  assert(centreX > 940 && centreX < 980);
  assert(centreY > 520 && centreY < 560);
  // The cap height of a 108 pixel face.
  assert(ink.highRow - ink.lowRow > 50 && ink.highRow - ink.lowRow < 110);
  free(pixels);
}

// The host may split a frame into tiles; drawn one by one and put back
// together they must match the frame drawn whole.
static void testTilesJoinIntoTheWholeFrame(void) {
  uint8_t *whole = DrawText(@"Text\nacross two lines", Frame, Frame);
  size_t bytesPerRow = 1920;
  const CGFloat bands[] = {-540, -317, -11, 0, 263, 540};
  for (size_t i = 0; i + 1 < sizeof(bands) / sizeof(bands[0]); i++) {
    CGRect tile = CGRectMake(-960, bands[i], 1920, bands[i + 1] - bands[i]);
    uint8_t *part = DrawText(@"Text\nacross two lines", Frame, tile);
    // The buffer's first row is the tile's bottom, this far above the frame's bottom.
    size_t firstRow = (size_t)(bands[i] + 540);
    assert(!memcmp(part, whole + firstRow * bytesPerRow, bytesPerRow * (size_t)CGRectGetHeight(tile)));
    free(part);
  }
  free(whole);
}

// A half-resolution preview must show the same picture at half the size.
static void testTypeScalesWithPreviewResolution(void) {
  uint8_t *full = DrawText(@"Text", Frame, Frame);
  CGRect half = CGRectMake(-480, -270, 960, 540);
  // Frame size stays full resolution: only the image shrinks.
  uint8_t *reduced = DrawText(@"Text", half, half);
  Ink a = InkBounds(full, 1920, 1080), b = InkBounds(reduced, 960, 540);
  double ratio = (double)(b.right - b.left) / (double)(a.right - a.left);
  assert(ratio > 0.47 && ratio < 0.53);
  free(full);
  free(reduced);
}

static void testNoLayoutClearsTheTile(void) {
  uint8_t *pixels = Draw(nil, Frame, CGRectMake(-960, -540, 1920, 64));
  for (size_t i = 0; i < 1920 * 64; i++) assert(!pixels[i]);
  free(pixels);
}

// FxPlug textures start at the bottom row, so the first line of text, at the
// top of the frame, belongs in the later rows. Upside-down text in the host
// came from storing the top row first.
static void testFirstLineIsAtTheTop(void) {
  uint8_t *pixels = DrawText(@"Text\nacross two lines", Frame, Frame);
  Ink upper = InkBounds(pixels + 540 * 1920, 1920, 540), lower = InkBounds(pixels, 1920, 540);
  assert(!upper.empty && !lower.empty);
  // "Text" is the narrower line.
  assert(upper.right - upper.left < lower.right - lower.left);
  free(pixels);
}

// The on-screen control draws the layout's box, so every pixel the render
// draws has to fall inside it, wherever and however the text is placed. The
// render only draws inside the draw bounds, so none may fall outside those
// either.
static void testBoxEnclosesTheDrawnText(void) {
  const CGPoint positions[] = {{0.5, 0.5}, {0.25, 0.8}, {0.9, 0.1}};
  TextStyle *tracked = [[TextStyle alloc] initWithFontName:@"Helvetica Neue"
                                                      size:108
                                                    colour:(TextColour){1, 1, 1, 1}
                                               lineSpacing:-20
                                                  tracking:15];
  for (size_t i = 0; i < 3; i++)
    for (TextAlignment alignment = TextAlignmentLeft; alignment <= TextAlignmentRight; ++alignment) {
      TextAnchor anchor = (TextAnchor)((i + alignment) % 3);
      TextLayout *layout = Layout(@"Wrapped jig\nQy", tracked, Aligned(positions[i], 0, alignment, anchor));
      uint8_t *pixels = Draw(layout, Frame, Frame);
      Ink ink = InkBounds(pixels, 1920, 1080);
      // Frame space starts at the frame's bottom-left corner, as the buffer does.
      CGRect box = layout.box, drawn = layout.drawBounds;
      assert(!ink.empty);
      assert(ink.left + 1 >= CGRectGetMinX(box) && ink.right <= CGRectGetMaxX(box) + 1);
      assert(ink.lowRow + 1 >= CGRectGetMinY(box) && ink.highRow <= CGRectGetMaxY(box) + 1);
      assert(ink.left >= CGRectGetMinX(drawn) && ink.right < CGRectGetMaxX(drawn));
      assert(ink.lowRow >= CGRectGetMinY(drawn) && ink.highRow < CGRectGetMaxY(drawn));
      free(pixels);
    }
}

// A style naming a missing font still draws, in the system font, and the
// type size sets the height of the ink.
static void testStyleDrawsAtItsSize(void) {
  uint8_t *missing = Draw(Layout(@"Text", MakeStyle(@"No Such Font Anywhere", 108), At(Centre)), Frame, Frame);
  assert(!InkBounds(missing, 1920, 1080).empty);
  free(missing);
  uint8_t *small = Draw(Layout(@"Text", MakeStyle(@"Helvetica Neue", 100), At(Centre)), Frame, Frame);
  uint8_t *large = Draw(Layout(@"Text", MakeStyle(@"Helvetica Neue", 200), At(Centre)), Frame, Frame);
  Ink a = InkBounds(small, 1920, 1080), b = InkBounds(large, 1920, 1080);
  double ratio = (double)(b.highRow - b.lowRow) / (double)(a.highRow - a.lowRow);
  assert(ratio > 1.9 && ratio < 2.1);
  free(small);
  free(large);
}

int main(void) {
  @autoreleasepool {
    testTextIsCentred();
    testTilesJoinIntoTheWholeFrame();
    testFirstLineIsAtTheTop();
    testTypeScalesWithPreviewResolution();
    testNoLayoutClearsTheTile();
    testBoxEnclosesTheDrawnText();
    testStyleDrawsAtItsSize();
  }
  puts("RasterTests passed");
  return 0;
}
