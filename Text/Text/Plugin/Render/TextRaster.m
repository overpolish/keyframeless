/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRaster.h"

// Draws one class of glyphs into a one-byte plane.
static BOOL TextRasterizePlane(TextScene *scene, TextGlyphs which, TextWordPick pick, BOOL shape, CGSize frame,
                               CGRect image, CGRect region, uint8_t *plane) {
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region);
  memset(plane, 0, width * height);
  // An alpha-only context records how much of each pixel the glyphs cover.
  CGContextRef context = CGBitmapContextCreate(plane, width, height, 8, width, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
  if (!context) return NO;
  // A bitmap context stores its top row first, but FxPlug textures start at the
  // region's bottom edge (docs/host/coordinates.md). Flipping the CTM makes the
  // first stored row the bottom one while glyphs stay upright in pixel space.
  CGContextTranslateCTM(context, 0, height);
  CGContextScaleCTM(context, 1, -1);
  // Frame space starts at the image's bottom-left corner and reaches its
  // top-right one whatever resolution the host renders at.
  CGContextTranslateCTM(context, CGRectGetMinX(image) - CGRectGetMinX(region), CGRectGetMinY(image) - CGRectGetMinY(region));
  CGContextScaleCTM(context, CGRectGetWidth(image) / frame.width, CGRectGetHeight(image) / frame.height);
  CGContextSetGrayFillColor(context, 1, 1);
  CGContextSetTextDrawingMode(context, kCGTextFill);
  [scene drawGlyphs:which words:pick shape:shape inContext:context];
  CGContextRelease(context);
  return YES;
}

BOOL TextRasterizeInputs(TextScene *scene, CGSize frame, CGRect image, CGRect region, uint8_t *shape,
                         uint8_t *opacity) {
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region), pixels = width * height;
  if (!width || !height || frame.width <= 0 || frame.height <= 0) return NO;
  memset(shape, 0, pixels * 4);
  memset(opacity, 0, pixels * 4);
  if (!scene) return YES;
  // Classes a scene cannot have are skipped: no accent without accented
  // words, no said word in a look that does not follow speech.
  BOOL accents = scene.state.look.accent && scene.state.markup.accentRanges.count;
  BOOL said = scene.said.word != NSNotFound;
  const struct {
    BOOL wanted;
    TextGlyphs which;
    TextWordPick pick;
  } classes[4] = {{YES, TextGlyphsAll, TextWordPickAll},
                  {accents, TextGlyphsAccented, TextWordPickAll},
                  {said, TextGlyphsAll, TextWordPickSaid},
                  {said, TextGlyphsAll, TextWordPickPrevious}};
  NSMutableData *full = [NSMutableData dataWithLength:pixels], *showing = [NSMutableData dataWithLength:pixels];
  uint8_t *fullPlane = full.mutableBytes, *showingPlane = showing.mutableBytes;
  for (size_t channel = 0; channel < 4; ++channel) {
    if (!classes[channel].wanted) continue;
    if (!TextRasterizePlane(scene, classes[channel].which, classes[channel].pick, YES, frame, image, region, fullPlane) ||
        !TextRasterizePlane(scene, classes[channel].which, classes[channel].pick, NO, frame, image, region, showingPlane))
      return NO;
    for (size_t i = 0; i < pixels; ++i) {
      uint8_t covered = fullPlane[i];
      if (!covered) continue;
      shape[i * 4 + channel] = covered;
      opacity[i * 4 + channel] = (uint8_t)MIN(255, (showingPlane[i] * 255 + covered / 2) / covered);
    }
  }
  return YES;
}
