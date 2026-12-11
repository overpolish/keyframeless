/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "OSCControl_Private.h"

#import "OSCDrawing.h"
#import "OSCTokens.h"
#import "RSMetal.h"

// Control callbacks arrive on several threads, so the state is atomic. Targets
// are part and handle together (OSCTarget).
@interface OSCControl ()
@property(atomic) NSInteger hoveredTarget;
@property(atomic) NSInteger draggedTarget;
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

- (BOOL)beginDrag:(OSCDrag)drag atTime:(CMTime)time {
  return NO;
}

- (BOOL)continueDrag:(OSCDrag)drag atTime:(CMTime)time {
  return NO;
}

- (NSString *)undoNameForDrag:(OSCDrag)drag {
  return drag.handle == OSCHandleBody ? @"Move" : @"Resize";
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

#pragma mark - Drawing

- (void)drawOSCWithWidth:(NSInteger)width
                  height:(NSInteger)height
              activePart:(NSInteger)activePart
        destinationImage:(FxImageTile *)destinationImage
                  atTime:(CMTime)time {
  RSMetal *metal = [RSMetal metalForRegistryID:destinationImage.deviceRegistryID];
  id<MTLTexture> texture = metal ? [destinationImage metalTextureForDevice:metal.device] : nil;
  if (!texture) return;
  OSCLayout layout;
  [self layout:&layout atTime:time];
  float scale = (float)[self screenScale];
  // Pressing keeps the active colour, so a drag changes only the cursor.
  NSInteger active = self.draggedTarget ?: self.hoveredTarget;
  OSCBoxShape boxes[OSCMaximumBoxes];
  for (NSUInteger b = 0; b < layout.boxCount; ++b) {
    OSCBoxShape *shape = &boxes[b];
    for (int c = 0; c < 4; ++c)
      shape->corners[c] = (simd_float2){(float)layout.corners[b][c].x, (float)layout.corners[b][c].y};
    shape->lineWidth = OSCLineWidth * scale;
    shape->edgeWidth = OSCEdgeWidth * scale;
    shape->cornerRadius = layout.boxes[b].handles & OSCHandlesCorners ? 0 : OSCCornerRadius * scale;
    shape->edgeColour = OSCEdgeColour;
    BOOL body = active == OSCTarget(layout.boxes[b].part, OSCHandleBody);
    shape->lineColour = body ? OSCActiveColour : OSCLineColour;
  }
  OSCHandleShape handles[OSCMaximumHandles];
  for (NSUInteger h = 0; h < layout.handleCount; ++h) {
    const OSCPlacedHandle *placed = &layout.handles[h];
    handles[h] = (OSCHandleShape){
        .centre = {(float)placed->centre.x, (float)placed->centre.y},
        .axis = {(float)placed->axis.x, (float)placed->axis.y},
        .length = (float)placed->length,
        .thickness = (float)placed->thickness,
        .edgeWidth = OSCEdgeWidth * scale,
        .fillColour = placed->target == active ? OSCActiveColour : OSCLineColour,
        .edgeColour = OSCEdgeColour,
    };
  }
  OSCDrawControls(metal, texture, boxes, layout.boxCount, handles, layout.handleCount);
}

#pragma mark - Pointer

- (void)hitTestOSCAtMousePositionX:(double)x
                    mousePositionY:(double)y
                        activePart:(NSInteger *)activePart
                            atTime:(CMTime)time {
  *activePart = [self targetAtCanvas:CGPointMake(x, y) atTime:time];
}

// The host draws only when a callback asks for it (docs/host/on-screen-controls.md),
// so a change of hovered target forces an update and nothing else does.
- (void)hoverTarget:(NSInteger)target forceUpdate:(BOOL *)forceUpdate atTime:(CMTime)time {
  [[self oscAPI] setCursor:[self cursorForTarget:target pressed:NO atTime:time]];
  if (self.hoveredTarget == target) return;
  self.hoveredTarget = target;
  *forceUpdate = YES;
}

- (OSCDrag)dragOfTarget:(NSInteger)target
               atCanvas:(CGPoint)canvas
                  frame:(CGSize)frame
              modifiers:(FxModifierKeys)modifiers {
  CGPoint point = [self frameFromCanvas:canvas frame:frame];
  return (OSCDrag){OSCTargetPart(target), OSCTargetHandle(target), self.pressPoint, point, frame, modifiers};
}

- (void)mouseDownAtPositionX:(double)x
                   positionY:(double)y
                  activePart:(NSInteger)activePart
                   modifiers:(FxModifierKeys)modifiers
                 forceUpdate:(BOOL *)forceUpdate
                      atTime:(CMTime)time {
  CGSize frame = [self frameSize];
  if (activePart == OSCPartNone || frame.width <= 0 || frame.height <= 0) return;
  self.pressPoint = [self frameFromCanvas:CGPointMake(x, y) frame:frame];
  if (![self beginDrag:[self dragOfTarget:activePart atCanvas:CGPointMake(x, y) frame:frame modifiers:modifiers]
                atTime:time])
    return;
  self.draggedTarget = activePart;
  [[self oscAPI] setCursor:[self cursorForTarget:activePart pressed:YES atTime:time]];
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
  NSInteger target = self.draggedTarget;
  CGSize frame = [self frameSize];
  if (target == OSCPartNone || frame.width <= 0 || frame.height <= 0) return;
  OSCDrag drag = [self dragOfTarget:target atCanvas:CGPointMake(x, y) frame:frame modifiers:modifiers];
  id<FxUndoAPI> undo = [self.apiManager apiForProtocol:@protocol(FxUndoAPI)];
  BOOL grouped = [undo startUndoGroup:[self undoNameForDrag:drag]];
  BOOL wrote = NO;
  @try {
    wrote = [self continueDrag:drag atTime:time];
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
  if (self.draggedTarget == OSCPartNone) return;
  self.draggedTarget = OSCPartNone;
  self.hoveredTarget = activePart;
  [[self oscAPI] setCursor:[self cursorForTarget:activePart pressed:NO atTime:time]];
  *forceUpdate = YES;
}

- (void)mouseMovedAtPositionX:(double)x
                    positionY:(double)y
                   activePart:(NSInteger)activePart
                    modifiers:(FxModifierKeys)modifiers
                  forceUpdate:(BOOL *)forceUpdate
                       atTime:(CMTime)time {
  [self hoverTarget:activePart forceUpdate:forceUpdate atTime:time];
}

- (void)mouseExitedAtPositionX:(double)x
                     positionY:(double)y
                     modifiers:(FxModifierKeys)modifiers
                   forceUpdate:(BOOL *)forceUpdate
                        atTime:(CMTime)time {
  [self hoverTarget:OSCPartNone forceUpdate:forceUpdate atTime:time];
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
