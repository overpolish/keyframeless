/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The floating panel: where it opens, how its row toggles it, dragging by the
// header, and closing on Escape, its close button, or the row leaving.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <stdio.h>

#import "ICFloatingPanel.h"
#import "ICPanelRow.h"

static BOOL Near(CGFloat a, CGFloat b) {
  return fabs(a - b) < 0.5;
}

// Beside the anchor, level with its top and to its left; to its right when
// the left has no room; at a remembered place when enough of it is on a
// screen, and back beside the anchor when not.
static void testPanelsOpenBesideTheirAnchor(void) {
  NSArray<NSValue *> *screens = @[ [NSValue valueWithRect:NSMakeRect(0, 0, 1920, 1080)] ];
  NSSize size = NSMakeSize(320, 420);
  NSRect inspector = NSMakeRect(1500, 600, 400, 24);
  NSRect beside = ICFloatingPanelFrame(size, inspector, nil, screens);
  assert(Near(NSMaxX(beside), 1492) && Near(NSMaxY(beside), 624));
  NSRect flipped = ICFloatingPanelFrame(size, NSMakeRect(100, 600, 400, 24), nil, screens);
  assert(Near(NSMinX(flipped), 508));
  NSRect low = ICFloatingPanelFrame(size, NSMakeRect(1500, 100, 400, 24), nil, screens);
  assert(Near(NSMinY(low), 0));
  NSValue *kept = [NSValue valueWithPoint:NSMakePoint(200, 900)];
  NSRect remembered = ICFloatingPanelFrame(size, inspector, kept, screens);
  assert(Near(NSMinX(remembered), 200) && Near(NSMaxY(remembered), 900));
  NSValue *gone = [NSValue valueWithPoint:NSMakePoint(5000, 900)];
  assert(NSEqualRects(ICFloatingPanelFrame(size, inspector, gone, screens), beside));
  NSValue *corner = [NSValue valueWithPoint:NSMakePoint(1900, 30)];
  assert(NSEqualRects(ICFloatingPanelFrame(size, inspector, corner, screens), beside));
}

static NSWindow *Window(void) {
  NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(1400, 300, 400, 300)
                                                 styleMask:NSWindowStyleMaskTitled
                                                   backing:NSBackingStoreBuffered
                                                     defer:NO];
  window.releasedWhenClosed = NO;
  return window;
}

// The row's button opens the panel as a child of the row's window, showing
// on, and closes it again; the close button, Escape and the row leaving its
// window close it too, each switching the button off.
static void testRowsTogglePanels(void) {
  NSWindow *window = Window();
  ICPanelRow *row = [[ICPanelRow alloc] initWithLabel:@"Style" symbolName:@"paintpalette" panelSize:NSMakeSize(320, 420)];
  row.frame = NSMakeRect(0, 100, 400, 24);
  [window.contentView addSubview:row];
  __block NSUInteger opened = 0;
  row.onPanelOpen = ^(ICFloatingPanel *panel) {
    panel.panelTitle = @"Extrude";
    ++opened;
  };
  [row.button performClick:nil];
  assert(row.panel.isShowing && row.panel.parentWindow == window && row.button.state == NSControlStateValueOn);
  assert(opened == 1 && [row.panel.panelTitle isEqualToString:@"Extrude"] && !row.panel.canBecomeKeyWindow);
  [row.button performClick:nil];
  assert(!row.panel.isShowing && row.button.state == NSControlStateValueOff && !row.panel.parentWindow);
  [row togglePanel];
  [row.panel.closeButton performClick:nil];
  assert(!row.panel.isShowing && row.button.state == NSControlStateValueOff);
  [row togglePanel];
  NSEvent *escape = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0
                                 windowNumber:0 context:nil characters:@"\x1b" charactersIgnoringModifiers:@"\x1b"
                                    isARepeat:NO keyCode:53];
  NSEvent *letter = [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0
                                 windowNumber:0 context:nil characters:@"a" charactersIgnoringModifiers:@"a"
                                    isARepeat:NO keyCode:0];
  assert(![row.panel handleKeyDown:letter] && row.panel.isShowing);
  assert([row.panel handleKeyDown:escape] && !row.panel.isShowing);
  [row togglePanel];
  [row removeFromSuperview];
  assert(!row.panel.isShowing && row.button.state == NSControlStateValueOff);
  [window close];
}

// A drag puts the panel where the cursor is, less where it was grabbed, and
// reports its top-left corner once it settles; it opens there next time.
static void testDraggingMovesAndRemembers(void) {
  NSWindow *window = Window();
  ICPanelRow *row = [[ICPanelRow alloc] initWithLabel:@"Style" symbolName:@"paintpalette" panelSize:NSMakeSize(320, 420)];
  row.frame = NSMakeRect(0, 100, 400, 24);
  [window.contentView addSubview:row];
  __block NSValue *remembered = nil;
  row.rememberedTopLeft = ^NSValue * {
    return remembered;
  };
  row.onPanelMoved = ^(NSPoint topLeft) {
    remembered = [NSValue valueWithPoint:topLeft];
  };
  [row togglePanel];
  NSRect start = row.panel.frame;
  NSPoint grab = NSMakePoint(NSMinX(start) + 100, NSMaxY(start) - 10);
  [row.panel beginDragAtScreenPoint:grab];
  [row.panel dragToScreenPoint:NSMakePoint(grab.x - 60, grab.y + 15)];
  [row.panel dragToScreenPoint:NSMakePoint(grab.x - 50, grab.y - 20)];
  [row.panel endDrag];
  assert(Near(NSMinX(row.panel.frame), NSMinX(start) - 50) && Near(NSMinY(row.panel.frame), NSMinY(start) - 20));
  assert(remembered && Near(remembered.pointValue.x, NSMinX(start) - 50) && Near(remembered.pointValue.y, NSMaxY(start) - 20));
  [row.panel dragToScreenPoint:NSMakePoint(0, 0)];
  assert(Near(NSMinX(row.panel.frame), NSMinX(start) - 50));
  // Reopened, it comes back where it was left, wherever this runs on screen.
  [row togglePanel];
  [row togglePanel];
  BOOL onScreen = NO;
  for (NSScreen *screen in NSScreen.screens)
    if (NSIntersectsRect(screen.visibleFrame, row.panel.frame)) onScreen = YES;
  if (onScreen) assert(Near(NSMinX(row.panel.frame), NSMinX(start) - 50));
  [row togglePanel];
  [window close];
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testPanelsOpenBesideTheirAnchor();
    testRowsTogglePanels();
    testDraggingMovesAndRemembers();
  }
  puts("FloatingPanelTests: placement, toggling, closing and dragging passed");
  return 0;
}
