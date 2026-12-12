/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextPreview.h"

#import "TextLayers.h"

TextState *TextPreviewState(TextTemplate *textTemplate, NSString *text, CGFloat size) {
  TextStyle *style = [[TextStyle alloc] initWithFontName:textTemplate.fontName
                                                    size:size
                                                  colour:textTemplate.textColour
                                             lineSpacing:textTemplate.lineSpacing * size
                                                tracking:textTemplate.tracking];
  TextPlacement placement = {{0.5, 0.5}, 0, textTemplate.alignment, TextAnchorMiddle};
  return [[TextState alloc] initWithText:text style:style placement:placement look:textTemplate.look timing:TextTimingStill];
}

TextState *TextPreviewFitted(TextState *state, CGSize aspect, CGFloat fill, CGSize *frame) {
  CGSize base = CGSizeMake(1080 * aspect.width / MAX(aspect.height, 1), 1080);
  TextLayout *still = [state layoutForFrame:base];
  if (!still) {
    *frame = base;
    return state;
  }
  CGFloat reach = 2 * state.look.reach * state.style.size;
  CGFloat zoom = MAX((CGRectGetWidth(still.box) + reach) / (base.width * fill),
                     (CGRectGetHeight(still.box) + reach) / (base.height * fill));
  zoom = MIN(MAX(zoom, 0.25), 4);
  CGSize zoomed = CGSizeMake(base.width * zoom, base.height * zoom);
  // The box's offset from its anchor does not depend on the frame, so one
  // layout at the zoomed frame tells how far to move Position to centre it.
  TextLayout *laid = [state layoutForFrame:zoomed];
  CGPoint position = state.placement.position;
  position.x += (zoomed.width / 2 - CGRectGetMidX(laid.box)) / zoomed.width;
  position.y += (zoomed.height / 2 - CGRectGetMidY(laid.box)) / zoomed.height;
  TextPlacement placement = state.placement;
  placement.position = position;
  *frame = zoomed;
  return [[TextState alloc] initWithText:state.markup.string
                                   style:state.style
                               placement:placement
                                    look:state.look
                                  timing:state.timing];
}

CGImageRef TextPreviewCreateImage(TextState *state, CGSize frame, CGSize pixels) {
  size_t width = (size_t)ceil(pixels.width), height = (size_t)ceil(pixels.height);
  if (!width || !height || frame.width <= 0 || frame.height <= 0) return NULL;
  CGColorSpaceRef sRGB = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGContextRef context = CGBitmapContextCreate(NULL, width, height, 8, width * 4, sRGB,
                                               (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
  CGColorSpaceRef gray = CGColorSpaceCreateDeviceGray();
  CGRect image = CGRectMake(0, 0, width, height);
  TextScene *scene = [TextScene sceneWithState:state frame:frame];
  CGRect region = TextMarkedRegion(scene, frame, image, image);
  TextLayers *layers = [TextLayers layersForScene:scene frame:frame image:image region:region];
  for (NSUInteger i = 0; context && i < layers.count; ++i) {
    RSMaskLayer layer = layers.layers[i];
    CGDataProviderRef provider =
        CGDataProviderCreateWithData(NULL, layer.mask.coverage, layer.mask.bytesPerRow * layer.mask.height, NULL);
    CGImageRef mask = CGImageCreate(layer.mask.width, layer.mask.height, 8, 8, layer.mask.bytesPerRow, gray,
                                    (CGBitmapInfo)kCGImageAlphaNone, provider, NULL, NO, kCGRenderingIntentDefault);
    CGDataProviderRelease(provider);
    if (!mask) continue;
    // Masks store their bottom row first and images their top row, so the
    // mask is drawn flipped into the region.
    CGContextSaveGState(context);
    CGContextTranslateCTM(context, CGRectGetMinX(region), CGRectGetMaxY(region));
    CGContextScaleCTM(context, 1, -1);
    CGContextClipToMask(context, CGRectMake(0, 0, layer.mask.width, layer.mask.height), mask);
    CGContextSetRGBFillColor(context, layer.colour.x, layer.colour.y, layer.colour.z, layer.colour.w);
    CGContextFillRect(context, CGRectMake(0, 0, layer.mask.width, layer.mask.height));
    CGContextRestoreGState(context);
    CGImageRelease(mask);
  }
  CGImageRef result = context ? CGBitmapContextCreateImage(context) : NULL;
  CGContextRelease(context);
  CGColorSpaceRelease(gray);
  CGColorSpaceRelease(sRGB);
  return result;
}
