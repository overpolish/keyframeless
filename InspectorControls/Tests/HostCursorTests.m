/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The host's cursors come from its installed LunaKit with their hotspots, and
// dragging an edge always has a cursor, AppKit's without a host.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <stdio.h>

#import "ICHostCursor.h"

static void testHostCursorsCarryTheirHotspots(void) {
  NSCursor *resize = ICHostCursor(@"ResizeLeftRightCursor");
  if (resize) {
    // LKCursor.plist puts its hotspot on the bar between the arrows.
    assert(NSEqualPoints(resize.hotSpot, NSMakePoint(15, 14)) && NSEqualSizes(resize.image.size, NSMakeSize(32, 32)));
    assert(ICResizeLeftRightCursor() == resize && ICHostCursor(@"ResizeLeftRightCursor") == resize);
  } else {
    assert(ICResizeLeftRightCursor() == NSCursor.resizeLeftRightCursor);
  }
  assert(ICHostCursor(@"NoSuchCursor") == nil);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testHostCursorsCarryTheirHotspots();
  }
  puts("HostCursorTests: host cursors with their hotspots, a cursor for dragging an edge with or without a host passed");
  return 0;
}
