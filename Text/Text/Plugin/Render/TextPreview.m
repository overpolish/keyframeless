/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextPreview.h"

#import "TextChain.h"
#import "TextMotionBlur.h"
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
// Previews play at 30 frames a second, each exposed since the one before, so
// a moving preview is blurred as a render in Final Cut Pro is.
static const double TextPreviewExposure = 1.0 / 30;

TextTiming TextPreviewLoopTiming(TextLook *look, NSString *text, double seconds) {
  NSUInteger words = [TextMarkup markupWithString:text].wordCount;
  double hold = look.followsSpeech ? MAX(TextPreviewHold, words * TextPreviewWordPace) : TextPreviewHold;
  // A layer that plays in by itself, such as Pen writing the text, plays in
  // alongside the in motion.
  double in = MAX(look.motion.in.duration, look.introDuration);
  double duration = in + hold + look.motion.out.duration;
  return (TextTiming){fmod(MAX(seconds, 0), duration + TextPreviewPause), duration, {YES, YES}, TextPreviewExposure};
}

TextState *TextPreviewAtTiming(TextState *state, TextTiming timing) {
  return [[TextState alloc] initWithText:state.markup.string
                                   style:state.style
                               placement:state.placement
                                    look:state.look
                                  timing:timing];
}

TextState *TextPreviewFitted(TextState *state, CGSize aspect, CGFloat fill, CGSize *frame) {
  CGSize base = CGSizeMake(1080 * aspect.width / MAX(aspect.height, 1), 1080);
  TextLayout *still = [state layoutForFrame:base];
  if (!still) {
    *frame = base;
    return state;
  }
  CGFloat reach = 2 * (state.look.outlineWidth + 0.5) * state.style.size;
  CGRect stillBounds = TextReachedBox(state, still);
  CGFloat zoom = MAX((CGRectGetWidth(stillBounds) + reach) / (base.width * fill),
                     (CGRectGetHeight(stillBounds) + reach) / (base.height * fill));
  zoom = MIN(MAX(zoom, 0.25), 4);
  CGSize zoomed = CGSizeMake(base.width * zoom, base.height * zoom);
  // The box's offset from its anchor does not depend on the frame, so one
  // layout at the zoomed frame tells how far to move Position to centre it.
  CGRect laid = TextReachedBox(state, [state layoutForFrame:zoomed]);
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

// What previews show behind a look that samples the picture under the title,
// as there is no footage in the gallery or the Creator: a bright gradient
// with soft discs and fine stripes, so bending and blurring show. Drawn, so it
// carries no licence, once per size, its bottom row first as renders store
// them.
static id<MTLTexture> TextPreviewBackdrop(RSMetal *metal, size_t width, size_t height) {
  static NSCache<NSString *, id<MTLTexture>> *drawn;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    drawn = [[NSCache alloc] init];
    drawn.countLimit = 8;
  });
  NSString *key = [NSString stringWithFormat:@"%llu %zux%zu", metal.device.registryID, width, height];
  id<MTLTexture> texture = [drawn objectForKey:key];
  if (texture) return texture;
  CGColorSpaceRef sRGB = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGContextRef context = CGBitmapContextCreate(NULL, width, height, 8, width * 4, sRGB, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
  if (!context) {
    CGColorSpaceRelease(sRGB);
    return nil;
  }
  CGContextTranslateCTM(context, 0, height);
  CGContextScaleCTM(context, 1, -1);
  CGFloat w = width, h = height;
  const CGFloat stops[] = {0.11, 0.23, 0.56, 1, 0.56, 0.18, 0.56, 1, 0.94, 0.54, 0.14, 1};
  CGGradientRef gradient = CGGradientCreateWithColorComponents(sRGB, stops, NULL, 3);
  CGContextDrawLinearGradient(context, gradient, CGPointZero, CGPointMake(w, h), 0);
  CGGradientRelease(gradient);
  const CGFloat discs[][5] = {{0.18, 0.3, 0.22, 1, 0.9}, {0.7, 0.72, 0.16, 0.6, 1}, {0.86, 0.25, 0.12, 1, 0.8},
                              {0.42, 0.85, 0.1, 1, 1}, {0.55, 0.38, 0.08, 0.7, 1}};
  for (int i = 0; i < 5; ++i) {
    const CGFloat *disc = discs[i];
    const CGFloat light[] = {disc[3], disc[4], 1, 0.45, disc[3], disc[4], 1, 0};
    CGGradientRef glow = CGGradientCreateWithColorComponents(sRGB, light, NULL, 2);
    CGPoint centre = CGPointMake(disc[0] * w, disc[1] * h);
    CGContextDrawRadialGradient(context, glow, centre, 0, centre, disc[2] * h * 2, 0);
    CGGradientRelease(glow);
  }
  CGContextSetRGBStrokeColor(context, 1, 1, 1, 0.14);
  CGContextSetLineWidth(context, MAX(h / 160, 1));
  for (CGFloat x = -h; x < w; x += h / 14) {
    CGContextMoveToPoint(context, x, 0);
    CGContextAddLineToPoint(context, x + h, h);
  }
  CGContextStrokePath(context);
  CGColorSpaceRelease(sRGB);
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm_sRGB
                                                                                       width:width
                                                                                      height:height
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageShaderRead;
  descriptor.storageMode = MTLStorageModeShared;
  texture = [metal.device newTextureWithDescriptor:descriptor];
  [texture replaceRegion:MTLRegionMake2D(0, 0, width, height) mipmapLevel:0 withBytes:CGBitmapContextGetData(context)
             bytesPerRow:width * 4];
  CGContextRelease(context);
  if (texture) [drawn setObject:texture forKey:key];
  return texture;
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
  if (!output) return NULL;
  id<MTLTexture> picture = TextLookReadsBackdrop(state.look) ? TextPreviewBackdrop(metal, width, height) : nil;
  if (!picture) {
    if (!TextRenderExposed(state, frame, image, image, metal, output, nil, NULL)) return NULL;
  } else {
    // The text over the sample picture, as it would lie over footage.
    id<MTLCommandBuffer> commands = [metal.queue commandBuffer];
    id<MTLTexture> text = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:width height:height forCommands:commands];
    TextBackdrop *backdrop = [TextBackdrop backdropWithTexture:picture frame:(CGRect){CGPointZero, frame}];
    if (!text || !TextRenderExposed(state, frame, image, image, metal, text, backdrop, NULL) ||
        !RSEncodeOver(metal, commands, text, picture, output)) {
      [commands commit];
      return NULL;
    }
    [commands commit];
    [commands waitUntilCompleted];
  }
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
