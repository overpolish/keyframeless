/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

// Where on a box the pointer grabbed it. Named for the box's own frame-space
// sides, y up, whatever the host's turn of the layer does to them on screen.
typedef NS_ENUM(NSInteger, OSCHandle) {
  OSCHandleBody = 0,
  OSCHandleBottomLeft,
  OSCHandleBottom,
  OSCHandleBottomRight,
  OSCHandleRight,
  OSCHandleTopRight,
  OSCHandleTop,
  OSCHandleTopLeft,
  OSCHandleLeft,
};

// Which handles a box shows. Corners draw as discs, sides as pills lying
// along their side. A box showing a point stands for the point at its centre,
// which may be empty: it draws no outline, only a disc there like a corner's,
// and a press on the disc drags its body.
typedef NS_OPTIONS(NSUInteger, OSCHandles) {
  OSCHandlesNone = 0,
  OSCHandlesCorners = 1 << 0,
  OSCHandlesLeftRight = 1 << 1,
  OSCHandlesTopBottom = 1 << 2,
  OSCHandlesPoint = 1 << 3,
};

static inline BOOL OSCHandleIsCorner(OSCHandle handle) {
  return handle == OSCHandleBottomLeft || handle == OSCHandleBottomRight || handle == OSCHandleTopRight ||
         handle == OSCHandleTopLeft;
}

// The handle's position on `rect` as fractions of its width and height.
static inline CGPoint OSCHandleUnitPosition(OSCHandle handle) {
  switch (handle) {
  case OSCHandleBottomLeft: return CGPointMake(0, 0);
  case OSCHandleBottom: return CGPointMake(0.5, 0);
  case OSCHandleBottomRight: return CGPointMake(1, 0);
  case OSCHandleRight: return CGPointMake(1, 0.5);
  case OSCHandleTopRight: return CGPointMake(1, 1);
  case OSCHandleTop: return CGPointMake(0.5, 1);
  case OSCHandleTopLeft: return CGPointMake(0, 1);
  case OSCHandleLeft: return CGPointMake(0, 0.5);
  case OSCHandleBody: break;
  }
  return CGPointMake(0.5, 0.5);
}
