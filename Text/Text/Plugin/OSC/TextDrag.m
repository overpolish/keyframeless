/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextDrag.h"

#import "TextParameters.h"

static CGPoint PointOnBox(CGRect box, CGPoint unit) {
  return CGPointMake(CGRectGetMinX(box) + unit.x * CGRectGetWidth(box), CGRectGetMinY(box) + unit.y * CGRectGetHeight(box));
}

static TextGeometry Scaled(TextGeometry start, CGRect box, OSCHandle handle, CGPoint delta, CGSize frame,
                           BOOL fromCentre) {
  CGPoint unit = OSCHandleUnitPosition(handle);
  CGPoint centre = CGPointMake(CGRectGetMidX(box), CGRectGetMidY(box));
  CGPoint corner = PointOnBox(box, unit);
  CGPoint anchor = fromCentre ? centre : PointOnBox(box, CGPointMake(1 - unit.x, 1 - unit.y));
  // How far along the line from the anchor through the corner the pointer
  // has taken the corner, so any drag direction scales evenly.
  CGPoint from = CGPointMake(corner.x - anchor.x, corner.y - anchor.y);
  CGPoint to = CGPointMake(from.x + delta.x, from.y + delta.y);
  CGFloat reach = from.x * from.x + from.y * from.y;
  if (!(reach > 0) || !(start.size > 0)) return start;
  CGFloat scale = (to.x * from.x + to.y * from.y) / reach;
  CGFloat size = fmin(fmax(start.size * scale, TextSizeMinimum), TextSizeMaximum);
  scale = size / start.size;
  TextGeometry result = start;
  result.size = size;
  if (start.placement.width > 0)
    result.placement.width = fmin(fmax(start.placement.width * scale, TextWidthMinimum), TextWidthMaximum);
  CGPoint moved = CGPointMake(anchor.x + (centre.x - anchor.x) * scale, anchor.y + (centre.y - anchor.y) * scale);
  result.placement.position = CGPointMake(moved.x / frame.width, moved.y / frame.height);
  return result;
}

static TextGeometry Widened(TextGeometry start, CGRect box, OSCHandle handle, CGPoint delta, CGSize frame,
                            BOOL fromCentre) {
  CGFloat side = handle == OSCHandleRight ? 1 : -1;
  CGFloat from = start.placement.width > 0 ? start.placement.width : CGRectGetWidth(box);
  CGFloat width = from + side * delta.x * (fromCentre ? 2 : 1);
  width = fmin(fmax(width, TextWidthMinimum), TextWidthMaximum);
  TextGeometry result = start;
  result.placement.width = width;
  if (!fromCentre) {
    CGFloat centre = side > 0 ? CGRectGetMinX(box) + width / 2 : CGRectGetMaxX(box) - width / 2;
    result.placement.position.x = centre / frame.width;
  }
  return result;
}

TextGeometry TextDragGeometry(TextGeometry start, CGRect box, OSCHandle handle, CGPoint delta, CGSize frame,
                              BOOL fromCentre) {
  if (frame.width <= 0 || frame.height <= 0) return start;
  if (OSCHandleIsCorner(handle)) return Scaled(start, box, handle, delta, frame, fromCentre);
  if (handle == OSCHandleLeft || handle == OSCHandleRight) return Widened(start, box, handle, delta, frame, fromCentre);
  if (handle != OSCHandleBody) return start;
  TextGeometry result = start;
  result.placement.position.x += delta.x / frame.width;
  result.placement.position.y += delta.y / frame.height;
  return result;
}
