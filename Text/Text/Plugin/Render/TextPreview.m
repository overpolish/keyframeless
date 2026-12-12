/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextPreview.h"

#import "TextChain.h"
#import "TextMarkup.h"
#import "TextMotion.h"

TextState *TextPreviewState(TextTemplate *textTemplate, NSString *text, CGFloat size) {
  TextStyle *style = [[TextStyle alloc] initWithFontName:textTemplate.fontName
                                                    size:size
                                                  colour:textTemplate.textColour
                                             lineSpacing:textTemplate.lineSpacing * size
                                                tracking:textTemplate.tracking];
  TextPlacement placement = {{0.5, 0.5}, 0, textTemplate.alignment, TextAnchorMiddle};
  return [[TextState alloc] initWithText:text style:style placement:placement look:textTemplate.look timing:TextTimingStill];
}

static const double TextPreviewHold = 1.2, TextPreviewWordPace = 0.4, TextPreviewPause = 0.4;

TextTiming TextPreviewLoopTiming(TextLook *look, NSString *text, double seconds) {
  NSUInteger words = [TextMarkup markupWithString:text].wordCount;
  double hold = look.followsSpeech ? MAX(TextPreviewHold, words * TextPreviewWordPace) : TextPreviewHold;
  double duration = [look.motion.in durationForWords:words] + hold + [look.motion.out durationForWords:words];
  return (TextTiming){fmod(MAX(seconds, 0), duration + TextPreviewPause), duration, {YES, YES}};
}

TextState *TextPreviewAtTiming(TextState *state, TextTiming timing) {
  return [[TextState alloc] initWithText:state.markup.string
                                   style:state.style
                               placement:state.placement
                                    look:state.look
                                  timing:timing];
}

// The text's box, grown by any background's padding, with every point its
// layers declare, so a label's tail shows whole.
static CGRect TextFittedBounds(TextState *state, TextLayout *layout) {
  CGRect bounds = TextPaddedBox(state, layout);
  CGFloat em = state.style.size;
  for (TextLayer *layer in state.look.layers)
    for (SSParameter *parameter in layer.parameters)
      if (parameter.kind == SSParameterPoint) {
        simd_float4 value = [layer valueForParameter:parameter];
        CGPoint point = CGPointMake(CGRectGetMidX(layout.box) + value.x * em, CGRectGetMidY(layout.box) + value.y * em);
        bounds = CGRectUnion(bounds, CGRectMake(point.x, point.y, 0, 0));
      }
  return bounds;
}

TextState *TextPreviewFitted(TextState *state, CGSize aspect, CGFloat fill, CGSize *frame) {
  CGSize base = CGSizeMake(1080 * aspect.width / MAX(aspect.height, 1), 1080);
  TextLayout *still = [state layoutForFrame:base];
  if (!still) {
    *frame = base;
    return state;
  }
  CGFloat reach = 2 * (state.look.outlineWidth + 0.5) * state.style.size;
  CGRect stillBounds = TextFittedBounds(state, still);
  CGFloat zoom = MAX((CGRectGetWidth(stillBounds) + reach) / (base.width * fill),
                     (CGRectGetHeight(stillBounds) + reach) / (base.height * fill));
  zoom = MIN(MAX(zoom, 0.25), 4);
  CGSize zoomed = CGSizeMake(base.width * zoom, base.height * zoom);
  // The box's offset from its anchor does not depend on the frame, so one
  // layout at the zoomed frame tells how far to move Position to centre it.
  CGRect laid = TextFittedBounds(state, [state layoutForFrame:zoomed]);
  CGPoint position = state.placement.position;
  position.x += (zoomed.width / 2 - CGRectGetMidX(laid)) / zoomed.width;
  position.y += (zoomed.height / 2 - CGRectGetMidY(laid)) / zoomed.height;
  TextPlacement placement = state.placement;
  placement.position = position;
  *frame = zoomed;
  return [[TextState alloc] initWithText:state.markup.string
                                   style:state.style
                               placement:placement
                                    look:state.look
                                  timing:state.timing];
}

static RSMetal *TextPreviewSuppliedMetal;

void TextPreviewUseMetal(RSMetal *metal) {
  TextPreviewSuppliedMetal = metal;
}

RSMetal *TextPreviewMetal(void) {
  if (TextPreviewSuppliedMetal) return TextPreviewSuppliedMetal;
  id<MTLDevice> device = MTLCreateSystemDefaultDevice();
  return device ? [RSMetal metalForRegistryID:device.registryID] : nil;
}

static void TextReleasePixels(void *__unused info, const void *data, size_t __unused size) {
  free((void *)data);
}

CGImageRef TextPreviewCreateImage(TextState *state, CGSize frame, CGSize pixels) {
  size_t width = (size_t)ceil(pixels.width), height = (size_t)ceil(pixels.height);
  RSMetal *metal = TextPreviewMetal();
  if (!width || !height || frame.width <= 0 || frame.height <= 0 || !metal) return NULL;
  // The layers work in linear light, as they do in Final Cut Pro, and the
  // target encodes what they leave to sRGB as it is written.
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm_sRGB
                                                                                       width:width
                                                                                      height:height
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageRenderTarget;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> output = [metal.device newTextureWithDescriptor:descriptor];
  CGRect image = CGRectMake(0, 0, width, height);
  if (!output || !TextRenderScene([TextScene sceneWithState:state frame:frame], frame, image, image, metal, output, NULL))
    return NULL;
  // The render stores its bottom row first and images their top row.
  size_t bytesPerRow = width * 4;
  uint8_t *flipped = malloc(bytesPerRow * height), *row = malloc(bytesPerRow);
  for (size_t y = 0; y < height; ++y) {
    [output getBytes:row bytesPerRow:bytesPerRow fromRegion:MTLRegionMake2D(0, y, width, 1) mipmapLevel:0];
    memcpy(flipped + (height - 1 - y) * bytesPerRow, row, bytesPerRow);
  }
  free(row);
  CGDataProviderRef provider = CGDataProviderCreateWithData(NULL, flipped, bytesPerRow * height, TextReleasePixels);
  CGColorSpaceRef sRGB = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGImageRef result = CGImageCreate(width, height, 8, 32, bytesPerRow, sRGB, (CGBitmapInfo)kCGImageAlphaPremultipliedLast,
                                    provider, NULL, NO, kCGRenderingIntentDefault);
  CGColorSpaceRelease(sRGB);
  CGDataProviderRelease(provider);
  return result;
}
