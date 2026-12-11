/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC_Private.h"

#import <simd/simd.h>

#import "TextMetal.h"
#import "TextOSCHover.h"
#import "TextParameters.h"
#import "TextShaderTypes.h"

enum { TextOSCPartNone = 0, TextOSCPartBox = 1 };

// Outline widths in screen points: a light line with a dark halo beyond it on
// each side keeps the box readable over any footage.
static const CGFloat TextOSCLineWidth = 1, TextOSCHaloWidth = 1;

// The band a hovered box wears beyond its line, in screen points, in the
// line's colour at the strength of the dark edge, which keeps it visible over
// bright text and footage. Arriving grows it from its start width to its full
// width as it fades in over the first third; leaving runs the same way back
// (TextOSCHover.h). It stays through a drag, so pressing changes only the
// cursor.
static const CGFloat TextOSCHoverStartWidth = 3, TextOSCHoverWidth = 8;
static const float TextOSCHoverAlpha = 0.45f;

static double TextOSCNow(void) {
  return NSProcessInfo.processInfo.systemUptime;
}

@implementation TextOSC

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager {
  if ((self = [super init])) _apiManager = apiManager;
  return self;
}

- (FxDrawingCoordinates)drawingCoordinates {
  return kFxDrawingCoordinates_CANVAS;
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
  shape->lineColour = (simd_float4){1, 1, 1, 1};
  double level = self.dragging ? 1 : TextOSCHoverLevel(self.hover, TextOSCNow());
  shape->hoverWidth =
      level <= 0 ? 0 : (TextOSCHoverStartWidth + (TextOSCHoverWidth - TextOSCHoverStartWidth) * level) * scale;
  shape->hoverColour = (simd_float4){1, 1, 1, TextOSCHoverAlpha * (float)fmin(1, level * 3)};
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
      texture ? [metal pipelineWithVertex:@"textControlVertex" fragment:@"textControlBox" format:texture.pixelFormat]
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

// The host draws only when a callback asks for it (docs/host/on-screen-controls.md),
// so turning the hover on or off forces an update, and so does every pointer
// event while the band is still on its way in or out.
- (void)updateHovered:(BOOL)hovered forceUpdate:(BOOL *)forceUpdate {
  double now = TextOSCNow();
  TextOSCHover hover = self.hover;
  if (hover.on != hovered) {
    hover = TextOSCHoverTurned(hover, hovered, now);
    self.hover = hover;
    *forceUpdate = YES;
  }
  if (!TextOSCHoverSettled(hover, now)) *forceUpdate = YES;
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
  // A press finishes the band's growth at once.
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
  id<FxParameterSettingAPI_v5> set = [self.apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  id<FxUndoAPI> undo = [self.apiManager apiForProtocol:@protocol(FxUndoAPI)];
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
  BOOL over = activePart == TextOSCPartBox;
  // Released over the box, the band stays; elsewhere it leaves from full.
  self.hover = over ? TextOSCHoverAt(YES, TextOSCNow()) : (TextOSCHover){1, TextOSCNow(), false};
  [[self oscAPI] setCursor:over ? NSCursor.openHandCursor : NSCursor.arrowCursor];
  *forceUpdate = YES;
}

- (void)mouseMovedAtPositionX:(double)x
                    positionY:(double)y
                   activePart:(NSInteger)activePart
                    modifiers:(FxModifierKeys)modifiers
                  forceUpdate:(BOOL *)forceUpdate
                       atTime:(CMTime)time {
  BOOL over = activePart == TextOSCPartBox;
  [[self oscAPI] setCursor:over ? NSCursor.openHandCursor : NSCursor.arrowCursor];
  [self updateHovered:over forceUpdate:forceUpdate];
}

- (void)mouseExitedAtPositionX:(double)x
                     positionY:(double)y
                     modifiers:(FxModifierKeys)modifiers
                   forceUpdate:(BOOL *)forceUpdate
                        atTime:(CMTime)time {
  // Leaving the viewer ends the pointer events that would carry the band out,
  // so it goes at once rather than stopping halfway.
  [[self oscAPI] setCursor:NSCursor.arrowCursor];
  self.hover = TextOSCHoverAt(NO, TextOSCNow());
  *forceUpdate = YES;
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
