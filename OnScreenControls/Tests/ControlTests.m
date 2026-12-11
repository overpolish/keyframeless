/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "OSCControl.h"

#import <assert.h>
#import <stdio.h>

// A host double: one object answering the on-screen control and undo APIs.
// The frame is 100 x 50 pixels and the canvas shows it at twice that size,
// offset by (10, 20), so frame and canvas pixels never coincide by accident.
@interface MockHost : NSObject <PROAPIAccessing>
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
  if (from == kFxDrawingCoordinates_OBJECT && to == kFxDrawingCoordinates_CANVAS) {
    *toX = x * 200 + 10;
    *toY = y * 100 + 20;
  } else {
    *toX = (x - 10) / 200;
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

// One box from (40, 20) to (60, 30) in frame pixels, part 1, recording drags.
@interface BoxControl : OSCControl
@property(nonatomic) NSInteger begun;
@property(nonatomic) NSMutableArray<NSValue *> *deltas;
@end

@implementation BoxControl
- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time {
  boxes[0] = (OSCBox){CGRectMake(40, 20, 20, 10), 1};
  return 1;
}
- (BOOL)beginDragOfPart:(NSInteger)part atTime:(CMTime)time {
  self.begun++;
  self.deltas = [NSMutableArray array];
  return YES;
}
- (BOOL)dragPart:(NSInteger)part by:(CGPoint)delta frame:(CGSize)frame atTime:(CMTime)time {
  [self.deltas addObject:[NSValue valueWithPoint:delta]];
  return YES;
}
- (NSString *)undoNameForPart:(NSInteger)part {
  return @"Move Box";
}
@end

static const CMTime Now = {0, 1, kCMTimeFlags_Valid, 0};

// Canvas position of a frame point under the mock's mapping.
static CGPoint Canvas(CGFloat x, CGFloat y) {
  return CGPointMake(x * 2 + 10, y * 2 + 20);
}

static NSInteger HitTest(BoxControl *control, CGPoint canvas) {
  NSInteger part = -1;
  [control hitTestOSCAtMousePositionX:canvas.x mousePositionY:canvas.y activePart:&part atTime:Now];
  return part;
}

// The box takes its margin on screen: 6 canvas pixels, 3 frame pixels here.
static void testHitTestIncludesTheScreenMargin(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  assert(HitTest(control, Canvas(50, 25)) == 1);
  assert(HitTest(control, Canvas(38, 25)) == 1);
  assert(HitTest(control, Canvas(36, 25)) == OSCPartNone);
  assert(HitTest(control, Canvas(50, 32.5)) == 1);
  assert(HitTest(control, Canvas(50, 34)) == OSCPartNone);
}

// Only a change of hovered part asks the host to redraw, and the cursor says
// whether the pointer is over something to drag.
static void testHoverRedrawsOnlyOnChange(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  BOOL force = NO;
  [control mouseMovedAtPositionX:0 positionY:0 activePart:1 modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && host.shownCursor == NSCursor.openHandCursor);
  force = NO;
  [control mouseMovedAtPositionX:0 positionY:0 activePart:1 modifiers:0 forceUpdate:&force atTime:Now];
  assert(!force);
  [control mouseExitedAtPositionX:0 positionY:0 modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && host.shownCursor == NSCursor.arrowCursor);
}

// A drag reports how far the pointer is from the press in frame pixels, and
// every tick opens and closes its own undo group under the part's name.
static void testDragsTickInTheirOwnUndoGroups(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  BOOL force = NO;
  CGPoint press = Canvas(50, 25), first = Canvas(53, 25), second = Canvas(55, 21);
  [control mouseDownAtPositionX:press.x positionY:press.y activePart:1 modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && control.begun == 1 && host.shownCursor == NSCursor.closedHandCursor && host.openGroups == 0);
  [control mouseDraggedAtPositionX:first.x positionY:first.y activePart:1 modifiers:0 forceUpdate:&force atTime:Now];
  assert(host.openGroups == 1 && host.closedGroups == 1);
  [control mouseDraggedAtPositionX:second.x positionY:second.y activePart:1 modifiers:0 forceUpdate:&force atTime:Now];
  assert(host.openGroups == 2 && host.closedGroups == 2 && [host.groupNames.lastObject isEqualToString:@"Move Box"]);
  assert(control.deltas.count == 2);
  NSPoint a = control.deltas[0].pointValue, b = control.deltas[1].pointValue;
  assert(fabs(a.x - 3) < 1e-9 && fabs(a.y) < 1e-9 && fabs(b.x - 5) < 1e-9 && fabs(b.y + 4) < 1e-9);

  force = NO;
  [control mouseUpAtPositionX:second.x positionY:second.y activePart:OSCPartNone modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && host.shownCursor == NSCursor.arrowCursor);
  [control mouseDraggedAtPositionX:first.x positionY:first.y activePart:1 modifiers:0 forceUpdate:&force atTime:Now];
  assert(control.deltas.count == 2 && host.openGroups == 2);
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
    testHoverRedrawsOnlyOnChange();
    testDragsTickInTheirOwnUndoGroups();
    testPressesOffTheBoxesAreIgnored();
  }
  puts("ControlTests passed");
  return 0;
}
