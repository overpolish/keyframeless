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

// The frame's size at full resolution. The pixel transform maps the frame's
// full-resolution units to the pixels of a render that may be reduced, so its
// scale along each axis turns the rendered size back into frame size.
static CGSize TextFrameSize(FxImageTile *destination, CGSize image) {
  FxMatrix44 *transform = destination.pixelTransform;
  FxPoint2D origin = [transform transform2DPoint:(FxPoint2D){0, 0}];
  FxPoint2D right = [transform transform2DPoint:(FxPoint2D){1, 0}];
  FxPoint2D up = [transform transform2DPoint:(FxPoint2D){0, 1}];
  CGFloat scaleX = hypot(right.x - origin.x, right.y - origin.y), scaleY = hypot(up.x - origin.x, up.y - origin.y);
  if (!transform || !(scaleX > 0) || !(scaleY > 0)) return image;
  return CGSizeMake(image.width / scaleX, image.height / scaleY);
}

BOOL TextRenderTile(TextState *state, FxImageTile *destination, NSError **error) {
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
  CGSize frame = TextFrameSize(destination, imageRect.size);
  // One layout serves the region and the drawing.
  TextLayout *layout = [TextLayout layoutWithText:state.text style:state.style frame:frame placement:state.placement];
  CGRect region = layout ? layout.drawBounds : CGRectNull;
  if (!CGRectIsNull(region)) {
    CGAffineTransform toPixels = CGAffineTransformMakeTranslation(imageRect.origin.x, imageRect.origin.y);
    toPixels = CGAffineTransformScale(toPixels, imageRect.size.width / frame.width, imageRect.size.height / frame.height);
    region = CGRectIntersection(CGRectIntegral(CGRectApplyAffineTransform(region, toPixels)), tileRect);
  }

  NSMutableData *coverage = nil;
  RSMask mask = {NULL, 0, 0, 0};
  simd_uint2 origin = {0, 0};
  if (!CGRectIsNull(region) && !CGRectIsEmpty(region)) {
    mask.width = (NSUInteger)CGRectGetWidth(region);
    mask.height = (NSUInteger)CGRectGetHeight(region);
    mask.bytesPerRow = mask.width;
    coverage = [NSMutableData dataWithLength:mask.bytesPerRow * mask.height];
    if (!TextRasterizeTile(layout, frame, imageRect, region, coverage.mutableBytes, mask.bytesPerRow)) {
      if (error) *error = TextRenderError(@"The text could not be laid out for this tile.");
      return NO;
    }
    mask.coverage = coverage.bytes;
    origin = (simd_uint2){(uint)(CGRectGetMinX(region) - tileRect.origin.x),
                          (uint)(CGRectGetMinY(region) - tileRect.origin.y)};
  }
  // The colour parameter's values arrive in the output's colour space, so
  // they go to the GPU unconverted (docs/host/parameters.md).
  TextColour colour = state.style.colour;
  simd_float4 fill = {(float)colour.red, (float)colour.green, (float)colour.blue, (float)colour.alpha};
  if (!RSDrawMask(metal, output, mask, origin, fill, @"Text Render")) {
    if (error) *error = TextRenderError(@"The GPU could not draw the text.");
    return NO;
  }
  return YES;
}
