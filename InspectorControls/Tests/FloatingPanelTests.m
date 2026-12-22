/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The floating panel: where it opens, how its row toggles it, dragging by the
// header, closing on Escape, its close button or the row leaving, and the
// host's shortcuts going to the host while it has the keyboard.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <stdio.h>

#import "ICFloatingPanel.h"
#import "ICPanelRow.h"
#import "ICColorWell.h"
#import "ICValueTextField_Private.h"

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

static NSEvent *Key(unsigned short code, NSString *characters, NSEventModifierFlags modifiers, NSInteger window) {
  return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:modifiers timestamp:0
                      windowNumber:window context:nil characters:characters charactersIgnoringModifiers:characters
                         isARepeat:NO keyCode:code];
}

// While the panel has the keyboard, Command-Z and Shift-Command-Z go to the
// host's Undo and Redo and Space to play and pause, except while typing in a
// field, where a space is the field's; keys pressed elsewhere are not its.
static void testKeysGoToTheHost(void) {
  NSWindow *window = Window();
  ICPanelRow *row = [[ICPanelRow alloc] initWithLabel:@"Style" symbolName:@"paintpalette" panelSize:NSMakeSize(320, 420)];
  row.frame = NSMakeRect(0, 100, 400, 24);
  [window.contentView addSubview:row];
  NSTextField *field = [NSTextField textFieldWithString:@"#ffffff"];
  NSView *body = [[NSView alloc] init];
  [body addSubview:field];
  row.panel.bodyView = body;
  __block NSUInteger undos = 0, redos = 0, toggles = 0;
  row.panel.onUndo = ^{
    ++undos;
  };
  row.panel.onRedo = ^{
    ++redos;
  };
  row.panel.onTogglePlayback = ^{
    ++toggles;
  };
  [row togglePanel];
  NSInteger inPanel = row.panel.windowNumber;
  assert(row.panel.canBecomeKeyWindow && !row.panel.isKeyWindow);
  assert([row.panel handleKeyDown:Key(6, @"z", NSEventModifierFlagCommand, inPanel)] && undos == 1);
  assert([row.panel handleKeyDown:Key(6, @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift, inPanel)] && redos == 1);
  assert([row.panel handleKeyDown:Key(49, @" ", 0, inPanel)] && toggles == 1);
  assert(![row.panel handleKeyDown:Key(6, @"z", NSEventModifierFlagCommand, window.windowNumber)] && undos == 1);
  [row.panel makeFirstResponder:field];
  assert(![row.panel handleKeyDown:Key(49, @" ", 0, inPanel)] && toggles == 1);
  [row togglePanel];
  [window close];
}

// The panel leaves the host the keyboard for clicks and takes it only to type
// into a field; its header and a colour well, views AppKit's controls are
// not, act on the first click, as the panel is seldom the key window.
static void testClicksLeaveTheHostTheKeyboard(void) {
  NSWindow *window = Window();
  ICPanelRow *row = [[ICPanelRow alloc] initWithLabel:@"Style" symbolName:@"paintpalette" panelSize:NSMakeSize(320, 420)];
  row.frame = NSMakeRect(0, 100, 400, 24);
  [window.contentView addSubview:row];
  ICColorWell *well = [[ICColorWell alloc] initWithFrame:NSMakeRect(0, 0, 40, 20)];
  ICValueTextField *field = [ICValueTextField valueField];
  NSView *body = [[NSView alloc] init];
  [body addSubview:well];
  [body addSubview:field];
  row.panel.bodyView = body;
  [row togglePanel];
  assert(row.panel.becomesKeyOnlyIfNeeded && !row.panel.isKeyWindow);
  assert([row.panel.headerView acceptsFirstMouse:nil] && [well acceptsFirstMouse:nil] && !field.needsPanelToBecomeKey);
  [field focusForKeyboardNavigation];
  assert(row.panel.isKeyWindow);
  [row togglePanel];
  [window close];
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
  assert(opened == 1 && [row.panel.panelTitle isEqualToString:@"Extrude"] && !row.panel.isKeyWindow);
  [row.button performClick:nil];
  assert(!row.panel.isShowing && row.button.state == NSControlStateValueOff && !row.panel.parentWindow);
  [row togglePanel];
  [row.panel.closeButton performClick:nil];
  assert(!row.panel.isShowing && row.button.state == NSControlStateValueOff);
  [row togglePanel];
  NSInteger inPanel = row.panel.windowNumber;
  assert(![row.panel handleKeyDown:Key(53, @"\x1b", 0, window.windowNumber)] && row.panel.isShowing);
  assert(![row.panel handleKeyDown:Key(0, @"a", 0, inPanel)] && row.panel.isShowing);
  assert([row.panel handleKeyDown:Key(53, @"\x1b", 0, inPanel)] && !row.panel.isShowing);
  [row togglePanel];
  [row removeFromSuperview];
  assert(!row.panel.isShowing && row.button.state == NSControlStateValueOff);
  [window close];
}

// The panel stays above the inspector's level however AppKit treats it as a
// child window: attached, its parent ordered again, or set to the normal
// level as at the end of a modal session. Below it, clicks lose their place.
static void testPanelsStayAboveTheInspector(void) {
  NSWindow *window = Window();
  [window orderFront:nil];
  ICPanelRow *row = [[ICPanelRow alloc] initWithLabel:@"Style" symbolName:@"paintpalette" panelSize:NSMakeSize(320, 420)];
  row.frame = NSMakeRect(0, 100, 400, 24);
  [window.contentView addSubview:row];
  [row togglePanel];
  NSWindowLevel above = NSPopUpMenuWindowLevel - 1;
  assert(row.panel.isShowing && row.panel.level == above);
  [window orderOut:nil];
  [window orderFront:nil];
  assert(row.panel.level == above);
  row.panel.level = NSNormalWindowLevel;
  assert(row.panel.level == above);
  [row togglePanel];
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
  NSRect start = row.panel.panelFrame;
  NSPoint grab = NSMakePoint(NSMinX(start) + 100, NSMaxY(start) - 10);
  [row.panel beginDragAtScreenPoint:grab];
  [row.panel dragToScreenPoint:NSMakePoint(grab.x - 60, grab.y + 15)];
  [row.panel dragToScreenPoint:NSMakePoint(grab.x - 50, grab.y - 20)];
  [row.panel endDrag];
  assert(Near(NSMinX(row.panel.panelFrame), NSMinX(start) - 50) && Near(NSMinY(row.panel.panelFrame), NSMinY(start) - 20));
  assert(remembered && Near(remembered.pointValue.x, NSMinX(start) - 50) && Near(remembered.pointValue.y, NSMaxY(start) - 20));
  [row.panel dragToScreenPoint:NSMakePoint(0, 0)];
  assert(Near(NSMinX(row.panel.panelFrame), NSMinX(start) - 50));
  // Reopened, it comes back where it was left, wherever this runs on screen.
  [row togglePanel];
  [row togglePanel];
  BOOL onScreen = NO;
  for (NSScreen *screen in NSScreen.screens)
    if (NSIntersectsRect(screen.visibleFrame, row.panel.panelFrame)) onScreen = YES;
  if (onScreen) assert(Near(NSMinX(row.panel.panelFrame), NSMinX(start) - 50));
  [row togglePanel];
  [window close];
}

// A row the host sizes with constraints, as the inspector does, still places
// its label at the inspector's inset and its button ending on the inspector's
// value edge, where the host's values end.
static void testRowsLayOutWhenSizedByConstraints(void) {
  NSWindow *window = Window();
  ICPanelRow *row = [[ICPanelRow alloc] initWithLabel:@"Style" symbolName:@"paintpalette" panelSize:NSMakeSize(320, 420)];
  row.translatesAutoresizingMaskIntoConstraints = NO;
  NSView *content = window.contentView;
  [content addSubview:row];
  [NSLayoutConstraint activateConstraints:@[
    [row.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
    [row.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
    [row.topAnchor constraintEqualToAnchor:content.topAnchor]
  ]];
  [window layoutIfNeeded];
  assert(Near(NSHeight(row.frame), 24) && Near(NSWidth(row.frame), 400));
  assert(Near(NSMinX(row.titleLabel.frame), 21) && Near(NSMaxX(row.button.frame), 306) && row.controlX > 100);
  [window close];
}

// Sized to a body, the panel keeps its top-left corner where it is and gives
// the body the size asked for, at once or, while it shows, eased there.
static void testPanelsSizeToTheirBody(void) {
  ICFloatingPanel *panel = [[ICFloatingPanel alloc] initWithSize:NSMakeSize(300, 400)];
  NSView *body = [[NSView alloc] initWithFrame:NSZeroRect];
  panel.bodyView = body;
  [panel setFrameOrigin:NSMakePoint(100, 300)];
  CGFloat top = NSMaxY(panel.panelFrame), left = NSMinX(panel.panelFrame);
  [panel setBodySize:NSMakeSize(300, 120) animated:NO];
  assert(fabs(NSMaxY(panel.panelFrame) - top) < 0.5 && fabs(NSHeight(body.frame) - 120) < 0.5 && NSWidth(panel.panelFrame) == 300);
  [panel setBodySize:NSMakeSize(360, 260) animated:NO];
  assert(fabs(NSMaxY(panel.panelFrame) - top) < 0.5 && fabs(NSHeight(body.frame) - 260) < 0.5);
  assert(fabs(NSWidth(body.frame) - 360) < 0.5 && fabs(NSMinX(panel.panelFrame) - left) < 0.5);
  [panel orderFront:nil];
  [panel setBodySize:NSMakeSize(300, 180) animated:YES];
  [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:ICFloatingPanelResize + 0.3]];
  assert(fabs(NSMaxY(panel.panelFrame) - top) < 0.5 && fabs(NSHeight(body.frame) - 180) < 0.5 && fabs(NSWidth(body.frame) - 300) < 0.5);
  [panel orderOut:nil];
}

// The panel draws its own shadow in room around it, with the window server's
// off; a click in that room finds nothing, one in the panel finds its body.
static void testPanelsDrawTheirOwnShadow(void) {
  ICFloatingPanel *panel = [[ICFloatingPanel alloc] initWithSize:NSMakeSize(300, 200)];
  NSView *body = [[NSView alloc] initWithFrame:NSZeroRect];
  panel.bodyView = body;
  [panel setFrameOrigin:NSMakePoint(100, 300)];
  NSRect window = panel.frame, shown = panel.panelFrame;
  assert(!panel.hasShadow && NSContainsRect(window, shown) && NSMinY(shown) - NSMinY(window) > NSMaxY(window) - NSMaxY(shown));
  NSView *root = panel.contentView;
  // The glass sizes what holds the panel's content as it lays out.
  [root layoutSubtreeIfNeeded];
  NSPoint margin = NSMakePoint(4, 4), inside = NSMakePoint(NSMidX(shown) - NSMinX(window), NSMinY(shown) - NSMinY(window) + 20);
  assert(![root hitTest:[root convertPoint:margin toView:root.superview]]);
  assert([root hitTest:[root convertPoint:inside toView:root.superview]] == body);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testPanelsOpenBesideTheirAnchor();
    testRowsTogglePanels();
    testPanelsStayAboveTheInspector();
    testKeysGoToTheHost();
    testClicksLeaveTheHostTheKeyboard();
    testDraggingMovesAndRemembers();
    testRowsLayOutWhenSizedByConstraints();
    testPanelsSizeToTheirBody();
    testPanelsDrawTheirOwnShadow();
  }
  puts("FloatingPanelTests: placement, toggling, staying above the inspector, closing, keys to the host, clicks that leave the host the keyboard, dragging, sizing to the body and its own shadow passed");
  return 0;
}
