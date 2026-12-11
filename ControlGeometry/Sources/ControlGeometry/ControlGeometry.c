/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#include "ControlGeometry.h"

#include <math.h>

simd_float2 ControlNormalizedFromCanvas(CGPoint canvas, CGSize surface) {
  return (simd_float2){(float)(2 * canvas.x / surface.width - 1), (float)(1 - 2 * canvas.y / surface.height)};
}

void ControlCoveringQuad(const CGPoint corners[4], CGFloat reach, CGSize surface, simd_float2 quad[6]) {
  CGFloat left = corners[0].x, right = corners[0].x, bottom = corners[0].y, top = corners[0].y;
  for (int i = 1; i < 4; ++i) {
    left = fmin(left, corners[i].x);
    right = fmax(right, corners[i].x);
    bottom = fmin(bottom, corners[i].y);
    top = fmax(top, corners[i].y);
  }
  left -= reach;
  bottom -= reach;
  right += reach;
  top += reach;
  const CGPoint points[6] = {{left, bottom}, {right, bottom}, {left, top}, {left, top}, {right, bottom}, {right, top}};
  for (int i = 0; i < 6; ++i) quad[i] = ControlNormalizedFromCanvas(points[i], surface);
}

CGRect ControlRectWithScreenMargin(CGRect rect, CGPoint origin, CGPoint right, CGPoint top, CGFloat margin) {
  if (CGRectIsNull(rect) || CGRectIsEmpty(rect)) return rect;
  // Canvas pixels per frame pixel along each side of the rect.
  CGFloat across = hypot(right.x - origin.x, right.y - origin.y) / CGRectGetWidth(rect);
  CGFloat up = hypot(top.x - origin.x, top.y - origin.y) / CGRectGetHeight(rect);
  if (!(across > 0) || !(up > 0)) return rect;
  return CGRectInset(rect, -margin / across, -margin / up);
}

CGFloat ControlCapsuleDistance(CGPoint point, CGPoint centre, CGPoint axis, CGFloat length, CGFloat thickness) {
  CGFloat dx = point.x - centre.x, dy = point.y - centre.y;
  CGFloat along = dx * axis.x + dy * axis.y, across = -dx * axis.y + dy * axis.x;
  // The straight part between the round ends; zero for a disc.
  CGFloat half = fmax(length - thickness, 0) * 0.5;
  along -= fmin(fmax(along, -half), half);
  return hypot(along, across) - thickness * 0.5;
}

int ControlCompassPoint(CGPoint direction) {
  if (direction.x == 0 && direction.y == 0) return 0;
  double turns = atan2(direction.y, direction.x) / (2 * M_PI);
  return ((int)lround(turns * 8) % 8 + 8) % 8;
}
