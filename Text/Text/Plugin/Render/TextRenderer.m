/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRenderer.h"

@import RenderSupport;

#import "TextLayout.h"
#import "TextRaster.h"

static NSError *TextRenderError(NSString *description) {
  return [NSError errorWithDomain:FxPlugErrorDomain
                             code:kFxError_InvalidParameter
                         userInfo:@{NSLocalizedDescriptionKey : description}];
}

BOOL TextRenderTile(NSString *text, CGPoint position, FxImageTile *destination, NSError **error) {
  RSMetal *metal = [RSMetal metalForRegistryID:destination.deviceRegistryID];
  id<MTLTexture> output = metal ? [destination metalTextureForDevice:metal.device] : nil;
  if (!output) {
    if (error) *error = TextRenderError(@"The output tile has no usable Metal device.");
    return NO;
  }

  // Only the part of the tile the text can mark is drawn on the CPU and
  // uploaded. Uploading whole frames cost 17 ms a frame at 4K and made the
  // text lag the on-screen control while the canvas zoomed.
  FxRect image = destination.imagePixelBounds, tile = destination.tilePixelBounds;
  CGRect tileRect = CGRectMake(tile.left, tile.bottom, output.width, output.height);
  CGRect imageRect = CGRectMake(image.left, image.bottom, image.right - image.left, image.top - image.bottom);
  CGRect region = TextLayoutDrawBounds(text, imageRect.size, position);
  if (!CGRectIsNull(region))
    region = CGRectIntersection(CGRectIntegral(CGRectOffset(region, imageRect.origin.x, imageRect.origin.y)), tileRect);

  NSMutableData *pixels = nil;
  RSRaster raster = {NULL, 0, 0, 0};
  simd_uint2 origin = {0, 0};
  if (!CGRectIsNull(region) && !CGRectIsEmpty(region)) {
    raster.width = (NSUInteger)CGRectGetWidth(region);
    raster.height = (NSUInteger)CGRectGetHeight(region);
    raster.bytesPerRow = raster.width * 4;
    pixels = [NSMutableData dataWithLength:raster.bytesPerRow * raster.height];
    if (!TextRasterizeTile(text, position, imageRect, region, pixels.mutableBytes, raster.bytesPerRow)) {
      if (error) *error = TextRenderError(@"The text could not be laid out for this tile.");
      return NO;
    }
    raster.pixels = pixels.bytes;
    origin = (simd_uint2){(uint)(CGRectGetMinX(region) - tileRect.origin.x),
                          (uint)(CGRectGetMinY(region) - tileRect.origin.y)};
  }
  if (!RSDrawRaster(metal, output, raster, origin, @"Text Render")) {
    if (error) *error = TextRenderError(@"The GPU could not draw the text.");
    return NO;
  }
  return YES;
}
