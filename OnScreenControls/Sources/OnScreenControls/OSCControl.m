/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "OSCControl_Private.h"

#import "RSMetal.h"

// How far apart on screen, in points, two presses can land and still count
// as one double-click: AppKit's own allowance is a few points.
static const CGFloat OSCClickReach = 4;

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

- (NSUInteger)marks:(OSCMark *)marks capacity:(NSUInteger)capacity atTime:(CMTime)time {
  return 0;
}

- (BOOL)capturesPressesAtTime:(CMTime)time {
  return NO;
}

- (BOOL)pressedOutsideAtTime:(CMTime)time {
  return NO;
}

- (BOOL)keyDown:(unichar)key modifiers:(FxModifierKeys)modifiers atTime:(CMTime)time {
  return NO;
}

- (NSCursor *)cursorForBodyOfPart:(NSInteger)part pressed:(BOOL)pressed {
  return pressed ? NSCursor.closedHandCursor : NSCursor.openHandCursor;
}

// Each group opens and closes within one callback: FxPlug scopes a group to
// the calling thread, and control callbacks arrive on different threads
// (docs/host/on-screen-controls.md).
- (BOOL)inUndoGroup:(NSString *)name edit:(BOOL (^)(void))edit {
  id<FxUndoAPI> undo = [self.apiManager apiForProtocol:@protocol(FxUndoAPI)];
  BOOL grouped = [undo startUndoGroup:name];
  @try {
    return edit();
  } @finally {
    if (grouped) [undo endUndoGroup];
  }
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

- (NSTimeInterval)pressClock {
  return NSProcessInfo.processInfo.systemUptime;
}

#pragma mark - Drawing

- (void)drawOSCWithWidth:(NSInteger)width
                  height:(NSInteger)height
              activePart:(NSInteger)activePart
        destinationImage:(FxImageTile *)destinationImage
                  atTime:(CMTime)time {
  RSMetal *metal = [RSMetal metalForRegistryID:destinationImage.deviceRegistryID];
  id<MTLTexture> texture = metal ? [destinationImage metalTextureForDevice:metal.device] : nil;
  if (texture) [self drawIntoTexture:texture metal:metal atTime:time];
}

#pragma mark - Pointer

- (void)hitTestOSCAtMousePositionX:(double)x
                    mousePositionY:(double)y
                        activePart:(NSInteger *)activePart
                            atTime:(CMTime)time {
  NSInteger target = [self targetAtCanvas:CGPointMake(x, y) atTime:time];
  *activePart = target == OSCPartNone && [self capturesPressesAtTime:time] ? OSCTargetOutside : target;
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
  return (OSCDrag){OSCTargetPart(target), OSCTargetHandle(target), self.pressPoint, point, frame, modifiers,
                   self.pressClickCount};
}

// The host reports no click count, so presses on the same target and spot
// within the system's double-click interval count up from 1.
- (NSInteger)countPressOn:(NSInteger)target atCanvas:(CGPoint)canvas {
  NSTimeInterval now = [self pressClock];
  CGPoint last = self.lastPressCanvas;
  BOOL again = target != OSCPartNone && target == self.lastPressTarget &&
               now - self.lastPressTime <= NSEvent.doubleClickInterval &&
               hypot(canvas.x - last.x, canvas.y - last.y) <= OSCClickReach * [self screenScale];
  NSInteger count = again ? self.pressClickCount + 1 : 1;
  self.lastPressTime = now;
  self.lastPressCanvas = canvas;
  self.lastPressTarget = target;
  self.pressClickCount = count;
  return count;
}

- (void)mouseDownAtPositionX:(double)x
                   positionY:(double)y
                  activePart:(NSInteger)activePart
                   modifiers:(FxModifierKeys)modifiers
                 forceUpdate:(BOOL *)forceUpdate
                      atTime:(CMTime)time {
  CGPoint canvas = CGPointMake(x, y);
  BOOL outside = activePart == OSCPartNone || activePart == OSCTargetOutside;
  [self countPressOn:outside ? OSCPartNone : activePart atCanvas:canvas];
  if (outside) {
    if ([self pressedOutsideAtTime:time]) *forceUpdate = YES;
    return;
  }
  CGSize frame = [self frameSize];
  if (frame.width <= 0 || frame.height <= 0) return;
  self.pressPoint = [self frameFromCanvas:canvas frame:frame];
  if (![self beginDrag:[self dragOfTarget:activePart atCanvas:canvas frame:frame modifiers:modifiers] atTime:time])
    return;
  self.draggedTarget = activePart;
  [[self oscAPI] setCursor:[self cursorForTarget:activePart pressed:YES atTime:time]];
  *forceUpdate = YES;
}

// Each drag tick that writes opens and closes its own undo group (inUndoGroup).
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
  NSString *undoName = [self undoNameForDrag:drag];
  BOOL changed = undoName ? [self inUndoGroup:undoName
                                         edit:^BOOL {
                                           return [self continueDrag:drag atTime:time];
                                         }]
                          : [self continueDrag:drag atTime:time];
  if (changed) *forceUpdate = YES;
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

// A claimed key stops the host acting on it (docs/host/on-screen-controls.md).
// Its release is claimed with it, so the host never sees half a key.
- (void)keyDownAtPositionX:(double)x
                 positionY:(double)y
                keyPressed:(unsigned short)asciiKey
                 modifiers:(FxModifierKeys)modifiers
               forceUpdate:(BOOL *)forceUpdate
                 didHandle:(BOOL *)didHandle
                    atTime:(CMTime)time {
  BOOL claimed = [self keyDown:asciiKey modifiers:modifiers atTime:time];
  self.claimingKeys = claimed;
  *didHandle = claimed;
  if (claimed) *forceUpdate = YES;
}

- (void)keyUpAtPositionX:(double)x
               positionY:(double)y
              keyPressed:(unsigned short)asciiKey
                 modifiers:(FxModifierKeys)modifiers
               forceUpdate:(BOOL *)forceUpdate
               didHandle:(BOOL *)didHandle
                  atTime:(CMTime)time {
  *didHandle = self.claimingKeys;
}

@end
