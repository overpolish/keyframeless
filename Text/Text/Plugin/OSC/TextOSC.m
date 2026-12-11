/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC_Private.h"

#import <simd/simd.h>

#import "TextLayout.h"
#import "TextMetal.h"
#import "TextParameters.h"
#import "TextShaderTypes.h"

// Outline widths in screen points: a light line with a dark halo beyond it on
// each side keeps the box readable over any footage.
static const CGFloat TextOSCLineWidth = 1, TextOSCHaloWidth = 1;

// The band a hovered box wears beyond its line, in screen points, in the
// line's colour at a quarter strength: present enough to say the box is under
// the pointer, quiet enough to leave the picture readable. The host gives a
// control no redraws of its own (docs/host/on-screen-controls.md), so the band
// appears at its full width rather than growing in.
static const CGFloat TextOSCHoverWidth = 8;
static const float TextOSCHoverAlpha = 0.24f;

// Space between the text and the box, in screen points. The host shows the
// picture a render behind the control while the canvas zooms
// (docs/host/rendering.md), so a box that hugs the glyphs lets an edge such
// as a T's bar cross the line until the render catches up.
static const CGFloat TextOSCPadding = 6;

@implementation TextOSC

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager {
  if ((self = [super init])) _apiManager = apiManager;
  return self;
}

- (FxDrawingCoordinates)drawingCoordinates {
  return kFxDrawingCoordinates_CANVAS;
}

#pragma mark - Geometry

// The host's API objects are per-callback proxies, so each call asks again
// rather than keeping one (docs/host/on-screen-controls.md).
- (id<FxOnScreenControlAPI_v4>)oscAPI {
  return [self.apiManager apiForProtocol:@protocol(FxOnScreenControlAPI_v4)];
}

- (CGSize)frameSize {
  NSUInteger width = 0, height = 0;
  double aspect = 1;
  [[self oscAPI] objectWidth:&width height:&height pixelAspectRatio:&aspect];
  return CGSizeMake(width, height);
}

- (BOOL)readText:(NSString **)text position:(CGPoint *)position atTime:(CMTime)time {
  id<FxParameterRetrievalAPI_v6> get = [self.apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  double x = 0.5, y = 0.5;
  if (!get || ![get getStringParameterValue:text fromParameter:TextParameterString] ||
      ![get getXValue:&x YValue:&y fromParameter:TextParameterPosition atTime:time])
    return NO;
  *position = CGPointMake(x, y);
  return YES;
}

// Object space is the frame normalized to 0...1 from its bottom-left corner.
- (CGPoint)canvasFromFrame:(CGPoint)point frame:(CGSize)frame {
  CGPoint canvas = CGPointZero;
  [[self oscAPI] convertPointFromSpace:kFxDrawingCoordinates_OBJECT
                                 fromX:point.x / frame.width
                                 fromY:point.y / frame.height
                               toSpace:kFxDrawingCoordinates_CANVAS
                                   toX:&canvas.x
                                   toY:&canvas.y];
  return canvas;
}

- (CGPoint)frameFromCanvas:(CGPoint)canvas frame:(CGSize)frame {
  CGPoint object = CGPointZero;
  [[self oscAPI] convertPointFromSpace:kFxDrawingCoordinates_CANVAS
                                 fromX:canvas.x
                                 fromY:canvas.y
                               toSpace:kFxDrawingCoordinates_OBJECT
                                   toX:&object.x
                                   toY:&object.y];
  return CGPointMake(object.x * frame.width, object.y * frame.height);
}

// The box the control draws and hit-tests, in frame space at `time`: the
// text's box padded by TextOSCPadding on screen, so the margin looks the same
// at any zoom. CGRectNull when there is no text.
- (CGRect)boxAtTime:(CMTime)time frame:(CGSize *)frame {
  *frame = [self frameSize];
  NSString *text = nil;
  CGPoint position;
  if (frame->width <= 0 || frame->height <= 0 || ![self readText:&text position:&position atTime:time])
    return CGRectNull;
  CGRect box = TextLayoutBox(text ?: @"", *frame, position);
  if (CGRectIsNull(box) || CGRectIsEmpty(box)) return box;
  // Canvas pixels per frame pixel along each side of the box, which takes in
  // the canvas zoom and any scale on the layer.
  CGPoint origin = [self canvasFromFrame:box.origin frame:*frame];
  CGPoint right = [self canvasFromFrame:CGPointMake(CGRectGetMaxX(box), CGRectGetMinY(box)) frame:*frame];
  CGPoint top = [self canvasFromFrame:CGPointMake(CGRectGetMinX(box), CGRectGetMaxY(box)) frame:*frame];
  CGFloat across = hypot(right.x - origin.x, right.y - origin.y) / CGRectGetWidth(box);
  CGFloat up = hypot(top.x - origin.x, top.y - origin.y) / CGRectGetHeight(box);
  if (across <= 0 || up <= 0) return box;
  CGFloat padding = TextOSCPadding * ([[self oscAPI] backingScaleFactor] ?: 1);
  return CGRectInset(box, -padding / across, -padding / up);
}

#pragma mark - Drawing

// One quad, in normalized device coordinates, covering `corners` and
// `reach` pixels around them for the shader's anti-aliased bands.
static void TextOSCCoveringQuad(const simd_float2 corners[4], float reach, CGSize surface, float quad[12]) {
  simd_float2 low = corners[0], high = corners[0];
  for (int i = 1; i < 4; ++i) {
    low = simd_min(low, corners[i]);
    high = simd_max(high, corners[i]);
  }
  low -= reach;
  high += reach;
  const simd_float2 points[6] = {low, {high.x, low.y}, {low.x, high.y}, {low.x, high.y}, {high.x, low.y}, high};
  for (int i = 0; i < 6; ++i) {
    // Canvas y = 0 is the texture's first row, normalized y = +1
    // (docs/host/on-screen-controls.md).
    quad[i * 2] = 2 * points[i].x / (float)surface.width - 1;
    quad[i * 2 + 1] = 1 - 2 * points[i].y / (float)surface.height;
  }
}

// The box at `time` in canvas pixels, styled for the control's state. NO when
// there is no text to draw a box around.
- (BOOL)shape:(TextControlBox *)shape atTime:(CMTime)time {
  CGSize frame;
  CGRect box = [self boxAtTime:time frame:&frame];
  if (CGRectIsNull(box)) return NO;
  CGPoint corners[4] = {{CGRectGetMinX(box), CGRectGetMinY(box)}, {CGRectGetMaxX(box), CGRectGetMinY(box)},
                        {CGRectGetMaxX(box), CGRectGetMaxY(box)}, {CGRectGetMinX(box), CGRectGetMaxY(box)}};
  for (int i = 0; i < 4; ++i) {
    CGPoint canvas = [self canvasFromFrame:corners[i] frame:frame];
    shape->corners[i] = (simd_float2){(float)canvas.x, (float)canvas.y};
  }
  float scale = (float)([[self oscAPI] backingScaleFactor] ?: 1);
  shape->lineWidth = TextOSCLineWidth * scale;
  shape->haloWidth = TextOSCHaloWidth * scale;
  shape->haloColour = (simd_float4){0, 0, 0, 0.45f};
  // The Keyframeless orange marks the box while it is being moved; hovering
  // only adds the band.
  BOOL dragging = self.dragging;
  shape->lineColour = dragging ? (simd_float4){1, 80 / 255.0f, 0, 1} : (simd_float4){1, 1, 1, 1};
  shape->hoverWidth = self.hovered && !dragging ? TextOSCHoverWidth * scale : 0;
  shape->hoverColour = (simd_float4){shape->lineColour.x, shape->lineColour.y, shape->lineColour.z, TextOSCHoverAlpha};
  return YES;
}

- (void)drawOSCWithWidth:(NSInteger)width
                  height:(NSInteger)height
              activePart:(NSInteger)activePart
        destinationImage:(FxImageTile *)destinationImage
                  atTime:(CMTime)time {
  TextMetal *metal = [TextMetal metalForRegistryID:destinationImage.deviceRegistryID];
  id<MTLTexture> texture = metal ? [destinationImage metalTextureForDevice:metal.device] : nil;
  id<MTLRenderPipelineState> pipeline =
      texture ? [metal pipelineWithVertex:@"textControlVertex"
                                 fragment:@"textControlBox"
                                   format:texture.pixelFormat
                                  blended:YES]
              : nil;
  if (!pipeline) return;

  // Canvas coordinates are the surface's pixels, not the width and height the
  // host passes in (docs/host/on-screen-controls.md).
  CGSize surface = CGSizeMake(texture.width, texture.height);
  TextControlBox shape = {0};
  float quad[12];
  BOOL visible = [self shape:&shape atTime:time];
  if (visible)
    TextOSCCoveringQuad(shape.corners, shape.lineWidth / 2 + MAX(shape.haloWidth, shape.hoverWidth) + 1, surface, quad);

  id<MTLCommandBuffer> buffer = [metal.queue commandBuffer];
  buffer.label = @"Text On-Screen Control";
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = texture;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
  if (visible) {
    [encoder setRenderPipelineState:pipeline];
    [encoder setVertexBytes:quad length:sizeof(quad) atIndex:0];
    [encoder setFragmentBytes:&shape length:sizeof(shape) atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
  }
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
}

@end
