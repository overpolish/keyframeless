/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextDrag.h"

#import "TextParameters.h"

static CGPoint PointOnBox(CGRect box, CGPoint unit) {
  return CGPointMake(CGRectGetMinX(box) + unit.x * CGRectGetWidth(box), CGRectGetMinY(box) + unit.y * CGRectGetHeight(box));
}

// Position for a box: its anchor point as a fraction of the frame.
static CGPoint PositionOfBox(CGRect box, TextPlacement placement, CGSize frame) {
  CGPoint anchor = PointOnBox(box, TextAnchorUnit(placement));
  return CGPointMake(anchor.x / frame.width, anchor.y / frame.height);
}

static TextGeometry Scaled(TextGeometry start, CGRect box, CGFloat padding, OSCHandle handle, CGPoint delta,
                           CGSize frame, BOOL fromCentre) {
  CGPoint unit = OSCHandleUnitPosition(handle);
  CGRect padded = CGRectInset(box, -padding, -padding);
  CGPoint corner = PointOnBox(padded, unit);
  CGPoint pivot = PointOnBox(padded, fromCentre ? CGPointMake(0.5, 0.5) : CGPointMake(1 - unit.x, 1 - unit.y));
  // How far along the line from the pivot through the corner the pointer has
  // taken the corner, so any drag direction scales evenly.
  CGPoint from = CGPointMake(corner.x - pivot.x, corner.y - pivot.y);
  CGPoint to = CGPointMake(from.x + delta.x, from.y + delta.y);
  CGFloat reach = from.x * from.x + from.y * from.y;
  if (!(reach > 0) || !(start.size > 0)) return start;
  CGFloat scale = (to.x * from.x + to.y * from.y) / reach;
  CGFloat size = fmin(fmax(start.size * scale, TextSizeMinimum), TextSizeMaximum);
  scale = size / start.size;
  TextGeometry result = start;
  result.size = size;
  result.lineSpacing = fmin(fmax(start.lineSpacing * scale, TextLineSpacingMinimum), TextLineSpacingMaximum);
  if (start.placement.width > 0)
    result.placement.width = fmin(fmax(start.placement.width * scale, TextWidthMinimum), TextWidthMaximum);
  CGRect scaled = CGRectMake(pivot.x + (CGRectGetMinX(box) - pivot.x) * scale,
                             pivot.y + (CGRectGetMinY(box) - pivot.y) * scale, CGRectGetWidth(box) * scale,
                             CGRectGetHeight(box) * scale);
  result.placement.position = PositionOfBox(scaled, start.placement, frame);
  return result;
}

static TextGeometry Widened(TextGeometry start, CGRect box, OSCHandle handle, CGPoint delta, CGSize frame,
                            BOOL fromCentre) {
  CGFloat side = handle == OSCHandleRight ? 1 : -1;
  CGFloat from = start.placement.width > 0 ? start.placement.width : CGRectGetWidth(box);
  CGFloat width = from + side * delta.x * (fromCentre ? 2 : 1);
  width = fmin(fmax(width, TextWidthMinimum), TextWidthMaximum);
  CGFloat left = fromCentre ? CGRectGetMidX(box) - width / 2 : side > 0 ? CGRectGetMinX(box) : CGRectGetMaxX(box) - width;
  TextGeometry result = start;
  result.placement.width = width;
  // Only the horizontal anchor moves; the vertical one keeps its edge however
  // the lines reflow.
  CGRect widened = CGRectMake(left, CGRectGetMinY(box), width, CGRectGetHeight(box));
  result.placement.position.x = PositionOfBox(widened, start.placement, frame).x;
  return result;
}

TextGeometry TextDragGeometry(TextGeometry start, CGRect box, CGFloat padding, OSCHandle handle, CGPoint delta,
                              CGSize frame, BOOL fromCentre) {
  if (frame.width <= 0 || frame.height <= 0) return start;
  if (OSCHandleIsCorner(handle)) return Scaled(start, box, padding, handle, delta, frame, fromCentre);
  if (handle == OSCHandleLeft || handle == OSCHandleRight) return Widened(start, box, handle, delta, frame, fromCentre);
  if (handle != OSCHandleBody) return start;
  TextGeometry result = start;
  result.placement.position.x += delta.x / frame.width;
  result.placement.position.y += delta.y / frame.height;
  return result;
}
