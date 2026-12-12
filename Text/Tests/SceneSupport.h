/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Scenes and masks for the suites that draw: a state in a look at a moment,
// and one paint of it for a frame of Frame's full-resolution size.
#pragma once
#import "TestSupport.h"
#import "TextRaster.h"

static inline TextState *MakeState(NSString *text, TextStyle *style, TextPlacement placement, TextLook *look,
                                   TextTiming timing) {
  return [[TextState alloc] initWithText:text style:style placement:placement look:look timing:timing];
}

static inline TextScene *MakeScene(NSString *text, TextStyle *style, TextPlacement placement) {
  return [TextScene sceneWithState:MakeState(text, style, placement, [TextLook plain], TextTimingStill)
                             frame:Frame.size];
}

static const TextPaint FacePaint = {TextPaintFace, 0, {0, 0}, TextGlyphsAll, TextWordPickAll};

// One paint of `scene` for `tile` of a frame rendered as `image`, into a
// buffer first filled with junk so a missed clear shows.
static inline uint8_t *Paint(TextScene *scene, TextPaint paint, CGRect image, CGRect tile) {
  size_t bytesPerRow = (size_t)CGRectGetWidth(tile);
  uint8_t *pixels = malloc(bytesPerRow * (size_t)CGRectGetHeight(tile));
  memset(pixels, 0xAB, bytesPerRow * (size_t)CGRectGetHeight(tile));
  assert(TextRasterize(scene, paint, nil, Frame.size, image, tile, pixels, bytesPerRow));
  return pixels;
}
