/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICFloatingPanel_Private.h"

// The cursor in screen space from the event's own CGEvent. Converting
// locationInWindow would mix a point measured against the panel's old frame
// with the frame the drag is changing, scattering the panel.
NSPoint ICCursorScreenPoint(NSEvent *event) {
  CGEventRef cg = event.CGEvent;
  if (cg) {
    CGPoint global = CGEventGetLocation(cg);
    return NSMakePoint(global.x, NSMaxY(NSScreen.screens.firstObject.frame) - global.y);
  }
  return event.window ? [event.window convertPointToScreen:event.locationInWindow] : event.locationInWindow;
}

@implementation ICFloatingPanel (Drag)

// After the press, the plug-in's process gets only a few of the drag's events
// addressed to the panel, and the window server will not run a window drag
// from a forwarded press, so the rest arrive through event monitors. The panel
// goes where the cursor is, less the grab, never by adding up deltas, so
// events seen twice or out of order cannot push it astray.
- (void)beginDragAtScreenPoint:(NSPoint)point {
  // A drag whose release never arrived ends at the next press.
  [self endDragQuietly];
  NSRect panel = self.panelFrame;
  self.dragGrab = NSMakePoint(point.x - NSMinX(panel), point.y - NSMinY(panel));
  self.dragging = YES;
  __weak ICFloatingPanel *weakSelf = self;
  NSEventMask mask = NSEventMaskLeftMouseDragged | NSEventMaskLeftMouseUp;
  void (^handle)(NSEvent *) = ^(NSEvent *event) {
    if (event.type == NSEventTypeLeftMouseUp) [weakSelf endDrag];
    else [weakSelf dragToScreenPoint:ICCursorScreenPoint(event)];
  };
  self.dragGlobalMonitor = [NSEvent addGlobalMonitorForEventsMatchingMask:mask handler:handle];
  self.dragLocalMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:mask
                                                            handler:^NSEvent *(NSEvent *event) {
                                                              handle(event);
                                                              return event;
                                                            }];
}

- (void)dragToScreenPoint:(NSPoint)point {
  if (!self.dragging) return;
  [self setFrameOrigin:NSMakePoint(point.x - self.dragGrab.x - ICPanelShadowInsets.left, point.y - self.dragGrab.y - ICPanelShadowInsets.bottom)];
}

- (void)endDrag {
  if (!self.dragging) return;
  [self endDragQuietly];
  NSRect panel = self.panelFrame;
  if (self.onMoved) self.onMoved(NSMakePoint(NSMinX(panel), NSMaxY(panel)));
}

@end

@implementation ICFloatingPanel (DragEnding)

- (void)endDragQuietly {
  self.dragging = NO;
  if (self.dragGlobalMonitor) [NSEvent removeMonitor:self.dragGlobalMonitor];
  if (self.dragLocalMonitor) [NSEvent removeMonitor:self.dragLocalMonitor];
  self.dragGlobalMonitor = nil;
  self.dragLocalMonitor = nil;
}

@end
