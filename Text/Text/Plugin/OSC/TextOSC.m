/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC.h"

#import <simd/simd.h>

#import "TextLayout.h"
#import "TextMetal.h"
#import "TextParameters.h"

enum { TextOSCPartNone = 0, TextOSCPartBox = 1 };

// Outline widths in screen points; a dark halo under a light line keeps the
// box readable over any footage.
static const CGFloat TextOSCLineWidth = 1, TextOSCHaloWidth = 3;

@interface TextOSC ()
@property(atomic) BOOL dragging;
@property(atomic) CGPoint pressPoint, pressPosition;
@end

@implementation TextOSC {
  __weak id<PROAPIAccessing> _apiManager;
}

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
  return [_apiManager apiForProtocol:@protocol(FxOnScreenControlAPI_v4)];
}

- (CGSize)frameSize {
  NSUInteger width = 0, height = 0;
  double aspect = 1;
  [[self oscAPI] objectWidth:&width height:&height pixelAspectRatio:&aspect];
  return CGSizeMake(width, height);
}

- (BOOL)readText:(NSString **)text position:(CGPoint *)position atTime:(CMTime)time {
  id<FxParameterRetrievalAPI_v6> get = [_apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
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

// The text's box in frame space at `time`, or CGRectNull when there is none.
- (CGRect)boxAtTime:(CMTime)time frame:(CGSize *)frame {
  *frame = [self frameSize];
  NSString *text = nil;
  CGPoint position;
  if (frame->width <= 0 || frame->height <= 0 || ![self readText:&text position:&position atTime:time])
    return CGRectNull;
  return TextLayoutBox(text ?: @"", *frame, position);
}

#pragma mark - Drawing

static void TextOSCAppendLine(NSMutableData *vertices, CGPoint a, CGPoint b, CGFloat width, CGSize surface) {
  CGFloat dx = b.x - a.x, dy = b.y - a.y, length = hypot(dx, dy);
  if (length <= 0) return;
  // Extend each end by half the width so the corners close.
  CGFloat ux = dx / length * width / 2, uy = dy / length * width / 2;
  CGPoint corners[4] = {
      {a.x - ux - uy, a.y - uy + ux}, {a.x - ux + uy, a.y - uy - ux},
      {b.x + ux - uy, b.y + uy + ux}, {b.x + ux + uy, b.y + uy - ux}};
  const int order[6] = {0, 1, 2, 2, 1, 3};
  for (int i = 0; i < 6; ++i) {
    CGPoint p = corners[order[i]];
    // Canvas space is y up and the texture's first row is its bottom
    // (docs/host/coordinates.md), so canvas y = 0 is normalized y = +1.
    float ndc[2] = {(float)(2 * p.x / surface.width - 1), (float)(1 - 2 * p.y / surface.height)};
    [vertices appendBytes:ndc length:sizeof(ndc)];
  }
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
                                 fragment:@"textControlFragment"
                                   format:texture.pixelFormat
                                  blended:YES]
              : nil;
  if (!pipeline) return;

  // Canvas coordinates are the surface's pixels, not the width and height the
  // host passes in (docs/host/on-screen-controls.md).
  CGSize surface = CGSizeMake(texture.width, texture.height);
  CGSize frame;
  CGRect box = [self boxAtTime:time frame:&frame];
  NSMutableData *halo = [NSMutableData data], *line = [NSMutableData data];
  if (!CGRectIsNull(box)) {
    CGFloat scale = [[self oscAPI] backingScaleFactor] ?: 1;
    CGPoint corners[4] = {
        [self canvasFromFrame:CGPointMake(CGRectGetMinX(box), CGRectGetMinY(box)) frame:frame],
        [self canvasFromFrame:CGPointMake(CGRectGetMaxX(box), CGRectGetMinY(box)) frame:frame],
        [self canvasFromFrame:CGPointMake(CGRectGetMaxX(box), CGRectGetMaxY(box)) frame:frame],
        [self canvasFromFrame:CGPointMake(CGRectGetMinX(box), CGRectGetMaxY(box)) frame:frame]};
    for (int i = 0; i < 4; ++i) {
      TextOSCAppendLine(halo, corners[i], corners[(i + 1) % 4], TextOSCHaloWidth * scale, surface);
      TextOSCAppendLine(line, corners[i], corners[(i + 1) % 4], TextOSCLineWidth * scale, surface);
    }
  }

  // The Keyframeless orange marks the box while it is the one being edited.
  BOOL active = activePart == TextOSCPartBox || self.dragging;
  simd_float4 haloColour = {0, 0, 0, 0.45f};
  simd_float4 lineColour = active ? (simd_float4){1, 80 / 255.0f, 0, 1} : (simd_float4){1, 1, 1, 1};

  id<MTLCommandBuffer> buffer = [metal.queue commandBuffer];
  buffer.label = @"Text On-Screen Control";
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = texture;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
  [encoder setRenderPipelineState:pipeline];
  NSData *passes[2] = {halo, line};
  simd_float4 colours[2] = {haloColour, lineColour};
  for (int i = 0; i < 2; ++i) {
    if (!passes[i].length) continue;
    [encoder setVertexBytes:passes[i].bytes length:passes[i].length atIndex:0];
    [encoder setFragmentBytes:&colours[i] length:sizeof(colours[i]) atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:passes[i].length / (sizeof(float) * 2)];
  }
  [encoder endEncoding];
  [buffer commit];
  [buffer waitUntilCompleted];
}

#pragma mark - Pointer

- (void)hitTestOSCAtMousePositionX:(double)x
                    mousePositionY:(double)y
                        activePart:(NSInteger *)activePart
                            atTime:(CMTime)time {
  CGSize frame;
  CGRect box = [self boxAtTime:time frame:&frame];
  BOOL inside = !CGRectIsNull(box) && CGRectContainsPoint(box, [self frameFromCanvas:CGPointMake(x, y) frame:frame]);
  *activePart = inside ? TextOSCPartBox : TextOSCPartNone;
}

- (void)mouseDownAtPositionX:(double)x
                   positionY:(double)y
                  activePart:(NSInteger)activePart
                   modifiers:(FxModifierKeys)modifiers
                 forceUpdate:(BOOL *)forceUpdate
                      atTime:(CMTime)time {
  NSString *text = nil;
  CGPoint position;
  CGSize frame = [self frameSize];
  if (activePart != TextOSCPartBox || frame.width <= 0 || frame.height <= 0 ||
      ![self readText:&text position:&position atTime:time])
    return;
  self.pressPoint = [self frameFromCanvas:CGPointMake(x, y) frame:frame];
  self.pressPosition = position;
  self.dragging = YES;
  [[self oscAPI] setCursor:NSCursor.closedHandCursor];
  *forceUpdate = YES;
}

// Each drag tick opens and closes its own undo group: FxPlug scopes a group to
// the calling thread, and control callbacks arrive on different threads
// (docs/host/on-screen-controls.md).
- (void)mouseDraggedAtPositionX:(double)x
                      positionY:(double)y
                     activePart:(NSInteger)activePart
                      modifiers:(FxModifierKeys)modifiers
                    forceUpdate:(BOOL *)forceUpdate
                         atTime:(CMTime)time {
  CGSize frame = [self frameSize];
  if (!self.dragging || frame.width <= 0 || frame.height <= 0) return;
  CGPoint point = [self frameFromCanvas:CGPointMake(x, y) frame:frame], press = self.pressPoint;
  CGPoint position = self.pressPosition;
  position.x += (point.x - press.x) / frame.width;
  position.y += (point.y - press.y) / frame.height;
  id<FxParameterSettingAPI_v5> set = [_apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  id<FxUndoAPI> undo = [_apiManager apiForProtocol:@protocol(FxUndoAPI)];
  BOOL grouped = [undo startUndoGroup:@"Move Text"];
  BOOL wrote = [set setXValue:position.x YValue:position.y toParameter:TextParameterPosition atTime:time];
  if (grouped) [undo endUndoGroup];
  if (wrote) *forceUpdate = YES;
}

- (void)mouseUpAtPositionX:(double)x
                 positionY:(double)y
                activePart:(NSInteger)activePart
                 modifiers:(FxModifierKeys)modifiers
               forceUpdate:(BOOL *)forceUpdate
                    atTime:(CMTime)time {
  if (!self.dragging) return;
  self.dragging = NO;
  [[self oscAPI] setCursor:activePart == TextOSCPartBox ? NSCursor.openHandCursor : NSCursor.arrowCursor];
  *forceUpdate = YES;
}

- (void)mouseMovedAtPositionX:(double)x
                    positionY:(double)y
                   activePart:(NSInteger)activePart
                    modifiers:(FxModifierKeys)modifiers
                  forceUpdate:(BOOL *)forceUpdate
                       atTime:(CMTime)time {
  [[self oscAPI] setCursor:activePart == TextOSCPartBox ? NSCursor.openHandCursor : NSCursor.arrowCursor];
}

- (void)mouseExitedAtPositionX:(double)x
                     positionY:(double)y
                     modifiers:(FxModifierKeys)modifiers
                   forceUpdate:(BOOL *)forceUpdate
                        atTime:(CMTime)time {
  [[self oscAPI] setCursor:NSCursor.arrowCursor];
}

#pragma mark - Keys

// Keys stay the host's for now.
- (void)keyDownAtPositionX:(double)x
                 positionY:(double)y
                keyPressed:(unsigned short)asciiKey
                 modifiers:(FxModifierKeys)modifiers
               forceUpdate:(BOOL *)forceUpdate
                 didHandle:(BOOL *)didHandle
                    atTime:(CMTime)time {
  *didHandle = NO;
}

- (void)keyUpAtPositionX:(double)x
               positionY:(double)y
              keyPressed:(unsigned short)asciiKey
               modifiers:(FxModifierKeys)modifiers
             forceUpdate:(BOOL *)forceUpdate
               didHandle:(BOOL *)didHandle
                  atTime:(CMTime)time {
  *didHandle = NO;
}

@end
