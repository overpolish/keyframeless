/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// What a control needs to edit content in place: click counts the host does
// not report, presses away from the boxes, claimed keys, drags that only
// select, and the caret drawn at a fixed width on screen.
#import "TestControl.h"

#import "OSCTokens.h"

static void Press(BoxControl *control, CGPoint canvas, NSInteger target) {
  BOOL force = NO;
  [control mouseDownAtPositionX:canvas.x positionY:canvas.y activePart:target modifiers:0 forceUpdate:&force atTime:Now];
  [control mouseUpAtPositionX:canvas.x positionY:canvas.y activePart:target modifiers:0 forceUpdate:&force atTime:Now];
}

// Quick presses on one spot of one target count up; a slow one, a distant
// one, another target or a press outside starts again from 1.
static void testPressesCountClicks(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  NSInteger body = OSCTarget(1, OSCHandleBody);
  CGPoint spot = Canvas(60, 35);
  NSTimeInterval quick = NSEvent.doubleClickInterval / 2;
  Press(control, spot, body);
  assert(control.begunDrag.clickCount == 1);
  control.clock += quick;
  Press(control, CGPointMake(spot.x + 3, spot.y), body);
  assert(control.begunDrag.clickCount == 2);
  control.clock += quick;
  Press(control, spot, body);
  assert(control.begunDrag.clickCount == 3);

  control.clock += NSEvent.doubleClickInterval * 2;
  Press(control, spot, body);
  assert(control.begunDrag.clickCount == 1);
  control.clock += quick;
  Press(control, CGPointMake(spot.x + 10, spot.y), body);
  assert(control.begunDrag.clickCount == 1);
  control.clock += quick;
  Press(control, spot, OSCTarget(1, OSCHandleRight));
  assert(control.begunDrag.clickCount == 1);
  control.clock += quick;
  Press(control, CGPointZero, OSCPartNone);
  control.clock += quick;
  Press(control, spot, OSCTarget(1, OSCHandleRight));
  assert(control.begunDrag.clickCount == 1);
}

// While capturing, the hit test claims the canvas outside the boxes, so the
// host passes those presses on; they reach pressedOutside, start no drag and
// show the arrow. The boxes still win where they are.
static void testCapturedPressesReachTheControl(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  CGPoint away = Canvas(5, 5);
  assert(HitTest(control, away) == OSCPartNone);
  control.captures = YES;
  NSInteger outside = HitTest(control, away);
  assert(outside != OSCPartNone && HitTest(control, Canvas(60, 35)) == OSCTarget(1, OSCHandleBody));
  BOOL force = NO;
  [control mouseMovedAtPositionX:away.x positionY:away.y activePart:outside modifiers:0 forceUpdate:&force atTime:Now];
  assert(host.shownCursor == NSCursor.arrowCursor);
  [control mouseDownAtPositionX:away.x positionY:away.y activePart:outside modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && control.outsidePresses == 1 && control.begun == 0);
}

// A key the control claims is kept from the host with its release and
// redraws the control; an unclaimed one, and its release, stay the host's.
static void testKeysAreClaimedWithTheirRelease(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  BOOL force = NO, handled = YES;
  [control keyDownAtPositionX:0 positionY:0 keyPressed:'a' modifiers:0 forceUpdate:&force didHandle:&handled atTime:Now];
  assert(!handled && !force);
  handled = YES;
  [control keyUpAtPositionX:0 positionY:0 keyPressed:'a' modifiers:0 forceUpdate:&force didHandle:&handled atTime:Now];
  assert(!handled);

  control.claimKeys = YES;
  [control keyDownAtPositionX:0 positionY:0 keyPressed:0xF702 modifiers:kFxModifierKey_SHIFT forceUpdate:&force didHandle:&handled atTime:Now];
  assert(handled && force);
  handled = NO;
  [control keyUpAtPositionX:0 positionY:0 keyPressed:0xF702 modifiers:0 forceUpdate:&force didHandle:&handled atTime:Now];
  assert(handled);
  assert([control.keys isEqualToArray:(@[ @'a', @0xF702 ])]);
}

// A drag that names no undo group, such as one that only selects, opens
// none but still redraws.
static void testSelectingDragsOpenNoUndoGroup(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  control.selecting = YES;
  BOOL force = NO;
  CGPoint press = Canvas(60, 35);
  NSInteger body = OSCTarget(1, OSCHandleBody);
  [control mouseDownAtPositionX:press.x positionY:press.y activePart:body modifiers:0 forceUpdate:&force atTime:Now];
  force = NO;
  [control mouseDraggedAtPositionX:press.x + 10 positionY:press.y activePart:body modifiers:0 forceUpdate:&force atTime:Now];
  assert(force && control.drags.count == 1 && host.openGroups == 0);
}

// An edit outside a drag runs in one named group, closed even when it throws.
static void testEditsRunInOneUndoGroup(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  assert([control inUndoGroup:@"Typing" edit:^BOOL { return YES; }]);
  assert(![control inUndoGroup:@"Typing" edit:^BOOL { return NO; }]);
  @try {
    [control inUndoGroup:@"Typing" edit:^BOOL { @throw [NSException exceptionWithName:@"Test" reason:nil userInfo:nil]; }];
    assert(NO);
  } @catch (NSException *exception) {
  }
  assert(host.openGroups == 3 && host.closedGroups == 3);
  assert([host.groupNames isEqualToArray:(@[ @"Typing", @"Typing", @"Typing" ])]);
}

// A caret is OSCCaretWidth wide on screen at any zoom and on a mirrored
// layer, centred on its rect's left edge, and runs the rect's height.
static void testCaretsKeepTheirScreenWidth(void) {
  MockHost *host = [[MockHost alloc] init];
  BoxControl *control = [[BoxControl alloc] initWithAPIManager:host];
  OSCMark caret = {CGRectMake(50, 20, 30, 20), OSCMarkCaret};
  for (int mirrored = 0; mirrored < 2; ++mirrored) {
    host.mirrored = mirrored;
    for (CGFloat scale = 1; scale <= 2; ++scale) {
      OSCFillShape fill;
      [control fillOfMark:caret frame:CGSizeMake(100, 50) scale:scale into:&fill];
      CGFloat x = mirrored ? -90 : 110, half = OSCCaretWidth * scale / 2;
      CGFloat left = MIN(fill.corners[0].x, fill.corners[1].x), right = MAX(fill.corners[0].x, fill.corners[1].x);
      assert(Near(left, x - half) && Near(right, x + half));
      assert(Near(fill.corners[0].y, 60) && Near(fill.corners[3].y, 100));
      assert(simd_equal(fill.colour, OSCCaretColour));
    }
  }
  // Still mirrored: a selection keeps its frame corners, flipped with the layer.
  OSCFillShape selection;
  [control fillOfMark:(OSCMark){CGRectMake(50, 20, 30, 20), OSCMarkSelection} frame:CGSizeMake(100, 50) scale:1 into:&selection];
  assert(Near(selection.corners[0].x, -90) && Near(selection.corners[2].x, -150) && Near(selection.corners[2].y, 100));
}

int main(void) {
  @autoreleasepool {
    testPressesCountClicks();
    testCapturedPressesReachTheControl();
    testKeysAreClaimedWithTheirRelease();
    testSelectingDragsOpenNoUndoGroup();
    testEditsRunInOneUndoGroup();
    testCaretsKeepTheirScreenWidth();
  }
  puts("EditingTests passed");
  return 0;
}
