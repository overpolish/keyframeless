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
  // SRCursor.plist gives the keyframe pointer's hotspot at the arrow's tip.
  NSCursor *keyframe = ICHostCursor(@"SelectKeyframe");
  // A host with one list has the other.
  assert(!resize || keyframe);
  if (keyframe) assert(NSEqualPoints(keyframe.hotSpot, NSMakePoint(8, 6)) && ICKeyframeCursor() == keyframe);
  else assert(ICKeyframeCursor() == NSCursor.arrowCursor);
  assert(ICHostCursor(@"NoSuchCursor") == nil);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testHostCursorsCarryTheirHotspots();
  }
  puts("HostCursorTests: host cursors with their hotspots, cursors for dragging an edge and over a keyframe with or without a host passed");
  return 0;
}
