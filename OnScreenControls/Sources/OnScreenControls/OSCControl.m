/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "OSCControl.h"

#import "ControlGeometry.h"
#import "OSCBoxDrawing.h"
#import "OSCTokens.h"
#import "RSMetal.h"

// Control callbacks arrive on several threads, so the state is atomic.
@interface OSCControl ()
@property(atomic) NSInteger hoveredPart;
@property(atomic) NSInteger draggedPart;
@property(atomic) CGPoint pressPoint;
@end

@implementation OSCControl

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager {
  if ((self = [super init])) _apiManager = apiManager;
  return self;
}

- (FxDrawingCoordinates)drawingCoordinates {
  return kFxDrawingCoordinates_CANVAS;
}

#pragma mark - Subclass defaults

- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time {
  return 0;
}

- (BOOL)beginDragOfPart:(NSInteger)part atTime:(CMTime)time {
  return NO;
}

- (BOOL)dragPart:(NSInteger)part by:(CGPoint)delta frame:(CGSize)frame atTime:(CMTime)time {
  return NO;
}

- (NSString *)undoNameForPart:(NSInteger)part {
  return @"Move";
}

#pragma mark - Host geometry

- (id<FxOnScreenControlAPI_v4>)oscAPI {
  return [self.apiManager apiForProtocol:@protocol(FxOnScreenControlAPI_v4)];
}

- (CGSize)frameSize {
  NSUInteger width = 0, height = 0;
  double aspect = 1;
  [[self oscAPI] objectWidth:&width height:&height pixelAspectRatio:&aspect];
  return CGSizeMake(width, height);
}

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

- (CGFloat)screenScale {
  return [[self oscAPI] backingScaleFactor] ?: 1;
}

// The subclass's boxes at `time` with the margin added on screen, so it looks
// the same at any zoom or layer scale.
- (NSUInteger)framedBoxes:(OSCBox *)boxes atTime:(CMTime)time frame:(CGSize *)frame {
  *frame = [self frameSize];
  if (frame->width <= 0 || frame->height <= 0) return 0;
  NSUInteger count = MIN([self boxes:boxes capacity:OSCMaximumBoxes atTime:time], (NSUInteger)OSCMaximumBoxes);
  CGFloat margin = OSCMargin * [self screenScale];
  for (NSUInteger i = 0; i < count; ++i) {
    CGRect rect = boxes[i].rect;
    if (CGRectIsNull(rect) || CGRectIsEmpty(rect)) continue;
    CGPoint origin = [self canvasFromFrame:rect.origin frame:*frame];
    CGPoint right = [self canvasFromFrame:CGPointMake(CGRectGetMaxX(rect), CGRectGetMinY(rect)) frame:*frame];
    CGPoint top = [self canvasFromFrame:CGPointMake(CGRectGetMinX(rect), CGRectGetMaxY(rect)) frame:*frame];
    boxes[i].rect = ControlRectWithScreenMargin(rect, origin, right, top, margin);
  }
  return count;
}

#pragma mark - Drawing

- (void)drawOSCWithWidth:(NSInteger)width
                  height:(NSInteger)height
              activePart:(NSInteger)activePart
        destinationImage:(FxImageTile *)destinationImage
                  atTime:(CMTime)time {
  RSMetal *metal = [RSMetal metalForRegistryID:destinationImage.deviceRegistryID];
  id<MTLTexture> texture = metal ? [destinationImage metalTextureForDevice:metal.device] : nil;
  if (!texture) return;
  OSCBox boxes[OSCMaximumBoxes];
  CGSize frame;
  NSUInteger count = [self framedBoxes:boxes atTime:time frame:&frame];
  OSCBoxShape shapes[OSCMaximumBoxes];
  NSUInteger drawn = 0;
  float scale = (float)[self screenScale];
  // Pressing keeps the active colour, so a drag changes only the cursor.
  NSInteger active = self.draggedPart ?: self.hoveredPart;
  for (NSUInteger i = 0; i < count; ++i) {
    CGRect rect = boxes[i].rect;
    if (CGRectIsNull(rect) || CGRectIsEmpty(rect)) continue;
    OSCBoxShape *shape = &shapes[drawn++];
    CGPoint corners[4] = {{CGRectGetMinX(rect), CGRectGetMinY(rect)}, {CGRectGetMaxX(rect), CGRectGetMinY(rect)},
                          {CGRectGetMaxX(rect), CGRectGetMaxY(rect)}, {CGRectGetMinX(rect), CGRectGetMaxY(rect)}};
    for (int c = 0; c < 4; ++c) {
      CGPoint canvas = [self canvasFromFrame:corners[c] frame:frame];
      shape->corners[c] = (simd_float2){(float)canvas.x, (float)canvas.y};
    }
    shape->lineWidth = OSCLineWidth * scale;
    shape->edgeWidth = OSCEdgeWidth * scale;
    shape->cornerRadius = OSCCornerRadius * scale;
    shape->edgeColour = OSCEdgeColour;
    shape->lineColour = boxes[i].part == active ? OSCActiveColour : OSCLineColour;
  }
  OSCDrawBoxes(metal, texture, shapes, drawn);
}

#pragma mark - Pointer

// The topmost box under the pointer, the last one listed.
- (NSInteger)partAtCanvasX:(double)x y:(double)y atTime:(CMTime)time {
  OSCBox boxes[OSCMaximumBoxes];
  CGSize frame;
  NSUInteger count = [self framedBoxes:boxes atTime:time frame:&frame];
  if (!count) return OSCPartNone;
  CGPoint point = [self frameFromCanvas:CGPointMake(x, y) frame:frame];
  for (NSUInteger i = count; i-- > 0;)
    if (!CGRectIsNull(boxes[i].rect) && CGRectContainsPoint(boxes[i].rect, point)) return boxes[i].part;
  return OSCPartNone;
}

- (void)hitTestOSCAtMousePositionX:(double)x
                    mousePositionY:(double)y
                        activePart:(NSInteger *)activePart
                            atTime:(CMTime)time {
  *activePart = [self partAtCanvasX:x y:y atTime:time];
}

// The host draws only when a callback asks for it (docs/host/on-screen-controls.md),
// so a change of hovered part forces an update and nothing else does.
- (void)hoverPart:(NSInteger)part forceUpdate:(BOOL *)forceUpdate {
  [[self oscAPI] setCursor:part != OSCPartNone ? NSCursor.openHandCursor : NSCursor.arrowCursor];
  if (self.hoveredPart == part) return;
  self.hoveredPart = part;
  *forceUpdate = YES;
}

- (void)mouseDownAtPositionX:(double)x
                   positionY:(double)y
                  activePart:(NSInteger)activePart
                   modifiers:(FxModifierKeys)modifiers
                 forceUpdate:(BOOL *)forceUpdate
                      atTime:(CMTime)time {
  CGSize frame = [self frameSize];
  if (activePart == OSCPartNone || frame.width <= 0 || frame.height <= 0 ||
      ![self beginDragOfPart:activePart atTime:time])
    return;
  self.pressPoint = [self frameFromCanvas:CGPointMake(x, y) frame:frame];
  self.draggedPart = activePart;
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
  NSInteger part = self.draggedPart;
  CGSize frame = [self frameSize];
  if (part == OSCPartNone || frame.width <= 0 || frame.height <= 0) return;
  CGPoint point = [self frameFromCanvas:CGPointMake(x, y) frame:frame], press = self.pressPoint;
  id<FxUndoAPI> undo = [self.apiManager apiForProtocol:@protocol(FxUndoAPI)];
  BOOL grouped = [undo startUndoGroup:[self undoNameForPart:part]];
  BOOL wrote = NO;
  @try {
    wrote = [self dragPart:part by:CGPointMake(point.x - press.x, point.y - press.y) frame:frame atTime:time];
  } @finally {
    if (grouped) [undo endUndoGroup];
  }
  if (wrote) *forceUpdate = YES;
}

- (void)mouseUpAtPositionX:(double)x
                 positionY:(double)y
                activePart:(NSInteger)activePart
                 modifiers:(FxModifierKeys)modifiers
               forceUpdate:(BOOL *)forceUpdate
                    atTime:(CMTime)time {
  if (self.draggedPart == OSCPartNone) return;
  self.draggedPart = OSCPartNone;
  self.hoveredPart = activePart;
  [[self oscAPI] setCursor:activePart != OSCPartNone ? NSCursor.openHandCursor : NSCursor.arrowCursor];
  *forceUpdate = YES;
}

- (void)mouseMovedAtPositionX:(double)x
                    positionY:(double)y
                   activePart:(NSInteger)activePart
                    modifiers:(FxModifierKeys)modifiers
                  forceUpdate:(BOOL *)forceUpdate
                       atTime:(CMTime)time {
  [self hoverPart:activePart forceUpdate:forceUpdate];
}

- (void)mouseExitedAtPositionX:(double)x
                     positionY:(double)y
                     modifiers:(FxModifierKeys)modifiers
                   forceUpdate:(BOOL *)forceUpdate
                        atTime:(CMTime)time {
  [self hoverPart:OSCPartNone forceUpdate:forceUpdate];
}

#pragma mark - Keys

// Keys stay the host's.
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
