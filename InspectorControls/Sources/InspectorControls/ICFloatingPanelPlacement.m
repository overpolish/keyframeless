/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// Adapted from the archived KeyframelessKit's KKFloatingPanel.

#import "ICFloatingPanel.h"

static const CGFloat ICPanelAnchorGap = 8;
static const CGFloat ICPanelMinimumShownWidth = 80, ICPanelMinimumShownHeight = 40;

static NSRect ICBestVisibleFrame(NSRect rect, NSArray<NSValue *> *visibleFrames) {
  NSRect best = visibleFrames.count ? visibleFrames.firstObject.rectValue : NSZeroRect;
  CGFloat bestArea = -1;
  for (NSValue *value in visibleFrames) {
    NSRect shown = NSIntersectionRect(rect, value.rectValue);
    CGFloat area = NSWidth(shown) * NSHeight(shown);
    if (area > bestArea) {
      best = value.rectValue;
      bestArea = area;
    }
  }
  return best;
}

// Checked screen by screen rather than against their union, so a frame across
// the gap between two displays does not pass on arithmetic no screen shows.
static BOOL ICFrameIsReachable(NSRect frame, NSArray<NSValue *> *visibleFrames) {
  for (NSValue *value in visibleFrames) {
    NSRect shown = NSIntersectionRect(frame, value.rectValue);
    if (NSWidth(shown) >= ICPanelMinimumShownWidth && NSHeight(shown) >= ICPanelMinimumShownHeight) return YES;
  }
  return NO;
}

NSRect ICFloatingPanelFrame(NSSize size, NSRect anchor, NSValue *rememberedTopLeft, NSArray<NSValue *> *visibleFrames) {
  if (rememberedTopLeft) {
    NSPoint topLeft = rememberedTopLeft.pointValue;
    NSRect remembered = NSMakeRect(topLeft.x, topLeft.y - size.height, size.width, size.height);
    if (ICFrameIsReachable(remembered, visibleFrames)) return remembered;
  }
  NSRect visible = ICBestVisibleFrame(anchor, visibleFrames);
  NSRect frame = NSMakeRect(NSMinX(anchor) - ICPanelAnchorGap - size.width, NSMaxY(anchor) - size.height, size.width,
                            size.height);
  if (NSMinX(frame) < NSMinX(visible)) frame.origin.x = NSMaxX(anchor) + ICPanelAnchorGap;
  frame.origin.x = MAX(MIN(NSMinX(frame), NSMaxX(visible) - size.width), NSMinX(visible));
  frame.origin.y = MAX(MIN(NSMinY(frame), NSMaxY(visible) - size.height), NSMinY(visible));
  return frame;
}
