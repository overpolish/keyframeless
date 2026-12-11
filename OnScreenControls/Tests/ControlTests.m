/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "OSCControl_Private.h"

#import <assert.h>
#import <stdio.h>

// A host double: one object answering the on-screen control and undo APIs.
// The frame is 100 x 50 pixels and the canvas shows it at twice that size,
// offset by (10, 20), so frame and canvas pixels never coincide by accident.
// `mirrored` flips the canvas left to right, as a host flip of the layer would.
@interface MockHost : NSObject <PROAPIAccessing>
@property(nonatomic) BOOL mirrored;
@property(nonatomic) NSCursor *shownCursor;
@property(nonatomic) NSInteger openGroups, closedGroups;
@property(nonatomic) NSMutableArray<NSString *> *groupNames;
@end

@implementation MockHost
- (instancetype)init {
  if ((self = [super init])) _groupNames = [NSMutableArray array];
  return self;
}
- (id)apiForProtocol:(Protocol *)protocol {
  return protocol == @protocol(FxOnScreenControlAPI_v4) || protocol == @protocol(FxUndoAPI) ? self : nil;
}
- (void)objectWidth:(NSUInteger *)width height:(NSUInteger *)height pixelAspectRatio:(double *)aspect {
  *width = 100;
  *height = 50;
  *aspect = 1;
}
- (double)backingScaleFactor {
  return 1;
}
- (void)convertPointFromSpace:(FxDrawingCoordinates)from
                        fromX:(double)x
                        fromY:(double)y
                      toSpace:(FxDrawingCoordinates)to
                          toX:(double *)toX
                          toY:(double *)toY {
  double sign = self.mirrored ? -1 : 1;
  if (from == kFxDrawingCoordinates_OBJECT && to == kFxDrawingCoordinates_CANVAS) {
    *toX = sign * x * 200 + 10;
    *toY = y * 100 + 20;
  } else {
    *toX = (x - 10) / (sign * 200);
    *toY = (y - 20) / 100;
  }
}
- (void)setCursor:(NSCursor *)cursor {
  self.shownCursor = cursor;
}
- (BOOL)startUndoGroup:(NSString *)name {
  [self.groupNames addObject:name];
  self.openGroups++;
  return YES;
}
- (BOOL)endUndoGroup {
  self.closedGroups++;
  return YES;
}
@end

// One box from (40, 20) to (80, 50) in frame pixels, part 1, recording drags.
// With the 6 point margin, 3 frame pixels here, its outline runs from (37, 17)
// to (83, 53).
@interface BoxControl : OSCControl
@property(nonatomic) CGRect rect;
@property(nonatomic) OSCHandles handles;
@property(nonatomic) NSInteger begun;
@property(nonatomic) NSMutableArray<NSValue *> *drags;
@end

@implementation BoxControl
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager {
  if ((self = [super initWithAPIManager:apiManager])) {
    _rect = CGRectMake(40, 20, 40, 30);
    _drags = [NSMutableArray array];
  }
  return self;
}
- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time {
  boxes[0] = (OSCBox){self.rect, 1, self.handles};
  return 1;
}
- (BOOL)beginDrag:(OSCDrag)drag atTime:(CMTime)time {
  self.begun++;
  return YES;
}
- (BOOL)continueDrag:(OSCDrag)drag atTime:(CMTime)time {
  [self.drags addObject:[NSValue valueWithBytes:&drag objCType:@encode(OSCDrag)]];
  return YES;
}
- (NSString *)undoNameForDrag:(OSCDrag)drag {
  return drag.handle == OSCHandleBody ? @"Move Box" : @"Resize Box";
}
- (OSCDrag)dragAt:(NSUInteger)index {
  OSCDrag drag;
  [self.drags[index] getValue:&drag size:sizeof(drag)];
  return drag;
}
@end

static const CMTime Now = {0, 1, kCMTimeFlags_Valid, 0};

// Canvas position of a frame point under the mock's unmirrored mapping.
static CGPoint Canvas(CGFloat x, CGFloat y) {
  return CGPointMake(x * 2 + 10, y * 2 + 20);
}

static NSInteger HitTest(BoxControl *control, CGPoint canvas) {
  NSInteger target = -1;
  [control hitTestOSCAtMousePositionX:canvas.x mousePositionY:canvas.y activePart:&target atTime:Now];
  return target;
}

static BOOL Near(CGFloat a, CGFloat b) {
  return fabs(a - b) < 1e-9;
}

// The box takes its margin on screen: 6 canvas pixels, 3 frame pixels here.
static void testHitTestIncludesTheScreenMargin(void) {
  // The control holds its API manager weakly, as it does the host's.
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  NSInteger body = OSCTarget(1, OSCHandleBody);
  assert(HitTest(control, Canvas(60, 35)) == body);
  assert(HitTest(control, Canvas(38, 35)) == body);
  assert(HitTest(control, Canvas(36, 35)) == OSCPartNone);
  assert(HitTest(control, Canvas(60, 52.5)) == body);
  assert(HitTest(control, Canvas(60, 54)) == OSCPartNone);
}

// Handles sit on the outline and win over the body under them, including the
// reach outside their shape; sides the box does not ask for show nothing.
static void testHandlesComeBeforeTheBody(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  control.handles = OSCHandlesCorners | OSCHandlesLeftRight;
  assert(HitTest(control, Canvas(37, 17)) == OSCTarget(1, OSCHandleBottomLeft));
  assert(HitTest(control, Canvas(38.5, 18.5)) == OSCTarget(1, OSCHandleBottomLeft));
  // 4 canvas pixels of disc plus 4 of reach, 4 frame pixels here.
  assert(HitTest(control, Canvas(87, 53)) == OSCTarget(1, OSCHandleTopRight));
  assert(HitTest(control, Canvas(88, 53)) == OSCPartNone);
  assert(HitTest(control, Canvas(83, 35)) == OSCTarget(1, OSCHandleRight));
  assert(HitTest(control, Canvas(37, 35)) == OSCTarget(1, OSCHandleLeft));
  assert(HitTest(control, Canvas(60, 53)) == OSCPartNone);
  assert(HitTest(control, Canvas(60, 52.5)) == OSCTarget(1, OSCHandleBody));
}

// A side too short on screen for its pill to clear the corner discs shows
// none, so the corners stay easy to grab on a small box.
static void testShortSidesHideTheirHandles(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  control.handles = OSCHandlesCorners | OSCHandlesLeftRight;
  control.rect = CGRectMake(40, 20, 40, 10);
  assert(HitTest(control, Canvas(84, 25)) == OSCPartNone);
  assert(HitTest(control, Canvas(83, 33)) == OSCTarget(1, OSCHandleTopRight));
}

// Only a change of hovered target asks the host to redraw. The cursor says
// what a press would do: a hand over the body, and over a handle a resize
// cursor pointing the way that handle moves on screen.
static void testHoverRedrawsOnlyOnChangeAndPicksTheCursor(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  control.handles = OSCHandlesCorners | OSCHandlesLeftRight;
  BOOL force = NO;
  NSInteger body = OSCTarget(1, OSCHandleBody), topRight = OSCTarget(1, OSCHandleTopRight);
  [control mouseMovedAtPositionX:0 positionY:0 activePart:body modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && host.shownCursor == NSCursor.openHandCursor);
  force = NO;
  [control mouseMovedAtPositionX:0 positionY:0 activePart:body modifiers:0 forceUpdate:&force atTime:Now];
  assert(!force);
  [control mouseMovedAtPositionX:0 positionY:0 activePart:topRight modifiers:0 forceUpdate:&force atTime:Now];
  NSCursor *upRight = [NSCursor frameResizeCursorFromPosition:NSCursorFrameResizePositionTopRight
                                                 inDirections:NSCursorFrameResizeDirectionsAll];
  NSCursor *upLeft = [NSCursor frameResizeCursorFromPosition:NSCursorFrameResizePositionTopLeft
                                                inDirections:NSCursorFrameResizeDirectionsAll];
  assert(force && [host.shownCursor isEqual:upRight]);
  host.mirrored = YES;
  [control mouseMovedAtPositionX:0 positionY:0 activePart:topRight modifiers:0 forceUpdate:&force atTime:Now];
  assert([host.shownCursor isEqual:upLeft]);
  // A wide box's corner lies nearly level with its centre, yet its cursor is
  // still the diagonal one.
  host.mirrored = NO;
  control.rect = CGRectMake(10, 20, 80, 10);
  [control mouseMovedAtPositionX:0 positionY:0 activePart:topRight modifiers:0 forceUpdate:&force atTime:Now];
  assert([host.shownCursor isEqual:upRight]);
  [control mouseExitedAtPositionX:0 positionY:0 modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && host.shownCursor == NSCursor.arrowCursor);
}

// A drag reports where it was pressed and where the pointer is now in frame
// pixels, with the keys held now, and every tick opens and closes its own
// undo group under the name the subclass gives it.
static void testDragsTickInTheirOwnUndoGroups(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  BOOL force = NO;
  NSInteger body = OSCTarget(1, OSCHandleBody);
  CGPoint press = Canvas(50, 25), first = Canvas(53, 25), second = Canvas(55, 21);
  [control mouseDownAtPositionX:press.x positionY:press.y activePart:body modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && control.begun == 1 && host.shownCursor == NSCursor.closedHandCursor && host.openGroups == 0);
  [control mouseDraggedAtPositionX:first.x positionY:first.y activePart:body modifiers:0 forceUpdate:&force atTime:Now];
  assert(host.openGroups == 1 && host.closedGroups == 1);
  [control mouseDraggedAtPositionX:second.x
                         positionY:second.y
                        activePart:body
                         modifiers:kFxModifierKey_OPTION
                       forceUpdate:&force
                            atTime:Now];
  assert(host.openGroups == 2 && host.closedGroups == 2 && [host.groupNames.lastObject isEqualToString:@"Move Box"]);
  assert(control.drags.count == 2);
  OSCDrag a = [control dragAt:0], b = [control dragAt:1];
  assert(a.part == 1 && a.handle == OSCHandleBody && a.modifiers == 0);
  assert(Near(a.press.x, 50) && Near(a.press.y, 25) && Near(a.point.x, 53) && Near(a.point.y, 25));
  assert(Near(b.point.x, 55) && Near(b.point.y, 21) && b.modifiers == kFxModifierKey_OPTION);
  assert(a.frame.width == 100 && a.frame.height == 50);

  force = NO;
  [control mouseUpAtPositionX:second.x positionY:second.y activePart:OSCPartNone modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && host.shownCursor == NSCursor.arrowCursor);
  [control mouseDraggedAtPositionX:first.x positionY:first.y activePart:body modifiers:0 forceUpdate:&force atTime:Now];
  assert(control.drags.count == 2 && host.openGroups == 2);
}

// A handle's drag names the handle, and the subclass names its undo.
static void testHandleDragsNameTheirHandle(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  control.handles = OSCHandlesCorners;
  BOOL force = NO;
  CGPoint press = Canvas(83, 53), moved = Canvas(90, 60);
  NSInteger target = HitTest(control, press);
  [control mouseDownAtPositionX:press.x positionY:press.y activePart:target modifiers:0 forceUpdate:&force atTime:Now];
  [control mouseDraggedAtPositionX:moved.x positionY:moved.y activePart:target modifiers:0 forceUpdate:&force atTime:Now];
  OSCDrag drag = [control dragAt:0];
  assert(drag.part == 1 && drag.handle == OSCHandleTopRight && Near(drag.point.x - drag.press.x, 7));
  assert([host.groupNames.lastObject isEqualToString:@"Resize Box"]);
}

// A press away from every box starts nothing.
static void testPressesOffTheBoxesAreIgnored(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  BOOL force = NO;
  [control mouseDownAtPositionX:0 positionY:0 activePart:OSCPartNone modifiers:0 forceUpdate:&force atTime:Now];
  [control mouseDraggedAtPositionX:30 positionY:30 activePart:OSCPartNone modifiers:0 forceUpdate:&force atTime:Now];
  assert(!force && control.begun == 0 && host.openGroups == 0);
}

int main(void) {
  @autoreleasepool {
    testHitTestIncludesTheScreenMargin();
    testHandlesComeBeforeTheBody();
    testShortSidesHideTheirHandles();
    testHoverRedrawsOnlyOnChangeAndPicksTheCursor();
    testDragsTickInTheirOwnUndoGroups();
    testHandleDragsNameTheirHandle();
    testPressesOffTheBoxesAreIgnored();
  }
  puts("ControlTests passed");
  return 0;
}
