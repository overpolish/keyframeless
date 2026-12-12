/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRenderer.h"

@import RenderSupport;

#import "TextChain.h"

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

  FxRect image = destination.imagePixelBounds, tile = destination.tilePixelBounds;
  CGRect tileRect = CGRectMake(tile.left, tile.bottom, output.width, output.height);
  CGRect imageRect = CGRectMake(image.left, image.bottom, image.right - image.left, image.top - image.bottom);
  CGSize frame = TextFrameSize(destination, imageRect.size);
  // Parameter colours arrive in the output's colour space, so they go to the
  // GPU unconverted (docs/host/parameters.md).
  NSError *problem = nil;
  if (!TextRenderScene([TextScene sceneWithState:state frame:frame], frame, imageRect, tileRect, destination.colorSpace, metal,
                       output, &problem)) {
    if (error) *error = TextRenderError(problem.localizedDescription ?: @"The GPU could not draw the text.");
    return NO;
  }
  return YES;
}
