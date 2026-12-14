/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRaster.h"

// An alpha-only context over a one-byte plane, transformed so the scene's
// frame space lands on `region` of `image`.
static CGContextRef TextPlaneContext(CGSize frame, CGRect image, CGRect region, uint8_t *plane) {
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region);
  memset(plane, 0, width * height);
  CGContextRef context = CGBitmapContextCreate(plane, width, height, 8, width, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
  if (!context) return NULL;
  CGContextConcatCTM(context, TextFrameToRegion(frame, image, region, height));
  CGContextSetTextDrawingMode(context, kCGTextFill);
  return context;
}

CGAffineTransform TextFrameToRegion(CGSize frame, CGRect image, CGRect region, size_t height) {
  // A bitmap context stores its top row first, but FxPlug textures start at the
  // region's bottom edge (docs/host/coordinates.md). Flipping makes the first
  // stored row the bottom one while glyphs stay upright in pixel space.
  CGAffineTransform transform = CGAffineTransformMake(1, 0, 0, -1, 0, (CGFloat)height);
  // Frame space starts at the image's bottom-left corner and reaches its
  // top-right one whatever resolution the host renders at.
  transform = CGAffineTransformTranslate(transform, CGRectGetMinX(image) - CGRectGetMinX(region),
                                         CGRectGetMinY(image) - CGRectGetMinY(region));
  return CGAffineTransformScale(transform, CGRectGetWidth(image) / frame.width, CGRectGetHeight(image) / frame.height);
}

// Draws one class of glyphs into a one-byte plane, recording how much of each
// pixel they cover.
static BOOL TextRasterizePlane(TextScene *scene, TextGlyphs which, TextWordPick pick, BOOL shape, CGSize frame,
                               CGRect image, CGRect region, uint8_t *plane) {
  CGContextRef context = TextPlaneContext(frame, image, region, plane);
  if (!context) return NO;
  CGContextSetGrayFillColor(context, 1, 1);
  [scene drawGlyphs:which words:pick shape:shape inContext:context];
  CGContextRelease(context);
  return YES;
}

// Each piece, a word or a character, filled with its number, unsmoothed and
// replacing what is there, so every pixel holds exactly the number of the
// piece drawn last over it. The outline is stroked too, three quarters of a
// pixel to either side, so every pixel the smoothed glyphs touch, whose
// middle lies within 0.71 pixels of the outline, has its piece: an edge pixel
// is part of its piece, not between pieces.
static BOOL TextRasterizePieces(CGSize frame, CGRect image, CGRect region, uint8_t *plane, NSUInteger count,
                                void (^draw)(NSUInteger piece, CGContextRef context)) {
  CGContextRef context = TextPlaneContext(frame, image, region, plane);
  if (!context) return NO;
  CGContextSetShouldAntialias(context, NO);
  CGContextSetBlendMode(context, kCGBlendModeCopy);
  CGContextSetTextDrawingMode(context, kCGTextFillStroke);
  CGContextSetLineWidth(context, 1.5 * frame.width / CGRectGetWidth(image));
  CGContextSetLineJoin(context, kCGLineJoinRound);
  for (NSUInteger i = 0; i < count; ++i) {
    CGFloat number = MIN(i + 1, (NSUInteger)255) / 255.0;
    CGContextSetGrayFillColor(context, 1, number);
    CGContextSetGrayStrokeColor(context, 1, number);
    draw(i, context);
  }
  CGContextRelease(context);
  return YES;
}

BOOL TextRasterizeInputs(TextScene *scene, CGSize frame, CGRect image, CGRect region, uint8_t *shape,
                         uint8_t *opacity, uint8_t *words, uint8_t *characters) {
  size_t width = (size_t)CGRectGetWidth(region), height = (size_t)CGRectGetHeight(region), pixels = width * height;
  if (!width || !height || frame.width <= 0 || frame.height <= 0) return NO;
  memset(shape, 0, pixels * 4);
  memset(opacity, 0, pixels * 4);
  memset(words, 0, pixels);
  if (characters) memset(characters, 0, pixels);
  if (!scene) return YES;
  if (!TextRasterizePieces(frame, image, region, words, scene.layout.words.count, ^(NSUInteger word, CGContextRef context) {
        [scene drawGlyphsOfWord:word inContext:context];
      }))
    return NO;
  if (characters && scene.characters &&
      !TextRasterizePieces(frame, image, region, characters, scene.characters.count,
                           ^(NSUInteger character, CGContextRef context) {
                             [scene drawGlyphsOfCharacter:character inContext:context];
                           }))
    return NO;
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
  // With every word at full opacity what shows is the whole shape, so it is
  // drawn once rather than again at each word's opacity.
  BOOL whole = scene.wordsShowWhole;
  NSMutableData *full = [NSMutableData dataWithLength:pixels], *showing = whole ? nil : [NSMutableData dataWithLength:pixels];
  uint8_t *fullPlane = full.mutableBytes, *showingPlane = showing.mutableBytes;
  for (size_t channel = 0; channel < 4; ++channel) {
    if (!classes[channel].wanted) continue;
    if (!TextRasterizePlane(scene, classes[channel].which, classes[channel].pick, YES, frame, image, region, fullPlane) ||
        (!whole &&
         !TextRasterizePlane(scene, classes[channel].which, classes[channel].pick, NO, frame, image, region, showingPlane)))
      return NO;
    for (size_t i = 0; i < pixels; ++i) {
      uint8_t covered = fullPlane[i];
      if (!covered) continue;
      shape[i * 4 + channel] = covered;
      opacity[i * 4 + channel] = whole ? 255 : (uint8_t)MIN(255, (showingPlane[i] * 255 + covered / 2) / covered);
    }
  }
  return YES;
}

id<MTLTexture> TextUploadedTexture(id<MTLDevice> device, const void *bytes, NSUInteger width, NSUInteger height,
                                   MTLPixelFormat format, NSUInteger bytesPerPixel) {
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format
                                                                                       width:width
                                                                                      height:height
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageShaderRead;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> texture = [device newTextureWithDescriptor:descriptor];
  [texture replaceRegion:MTLRegionMake2D(0, 0, width, height) mipmapLevel:0 withBytes:bytes bytesPerRow:width * bytesPerPixel];
  return texture;
}
