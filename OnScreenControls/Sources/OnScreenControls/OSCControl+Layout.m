/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "OSCControl_Private.h"

#import "ControlGeometry.h"
#import "OSCTokens.h"

static CGPoint Offset(CGPoint a, CGPoint b) {
  return CGPointMake(b.x - a.x, b.y - a.y);
}

static CGPoint Unit(CGPoint vector) {
  CGFloat length = hypot(vector.x, vector.y);
  return length > 0 ? CGPointMake(vector.x / length, vector.y / length) : CGPointMake(1, 0);
}

@implementation OSCControl (Layout)

- (void)layout:(OSCLayout *)layout atTime:(CMTime)time {
  layout->boxCount = layout->handleCount = 0;
  layout->frame = [self frameSize];
  CGSize frame = layout->frame;
  if (frame.width <= 0 || frame.height <= 0) return;
  OSCBox listed[OSCMaximumBoxes];
  NSUInteger count = MIN([self boxes:listed capacity:OSCMaximumBoxes atTime:time], (NSUInteger)OSCMaximumBoxes);
  CGFloat scale = [self screenScale];
  for (NSUInteger i = 0; i < count; ++i) {
    CGRect rect = listed[i].rect;
    if (CGRectIsNull(rect) || (CGRectIsEmpty(rect) && !(listed[i].handles & OSCHandlesPoint))) continue;
    CGPoint origin = [self canvasFromFrame:rect.origin frame:frame];
    CGPoint right = [self canvasFromFrame:CGPointMake(CGRectGetMaxX(rect), CGRectGetMinY(rect)) frame:frame];
    CGPoint top = [self canvasFromFrame:CGPointMake(CGRectGetMinX(rect), CGRectGetMaxY(rect)) frame:frame];
    rect = ControlRectWithScreenMargin(rect, origin, right, top, OSCMargin * scale);
    NSUInteger b = layout->boxCount++;
    layout->boxes[b] = listed[i];
    layout->boxes[b].rect = rect;
    CGPoint corners[4] = {{CGRectGetMinX(rect), CGRectGetMinY(rect)}, {CGRectGetMaxX(rect), CGRectGetMinY(rect)},
                          {CGRectGetMaxX(rect), CGRectGetMaxY(rect)}, {CGRectGetMinX(rect), CGRectGetMaxY(rect)}};
    for (int c = 0; c < 4; ++c) layout->corners[b][c] = [self canvasFromFrame:corners[c] frame:frame];
    [self placeHandlesOfBox:b inLayout:layout scale:scale];
  }
}

// Handles sit on the box's outline, where the margin put it, so they read as
// part of the line rather than of the content.
- (void)placeHandlesOfBox:(NSUInteger)b inLayout:(OSCLayout *)layout scale:(CGFloat)scale {
  OSCHandles shown = layout->boxes[b].handles;
  const CGPoint *c = layout->corners[b];
  if (shown & OSCHandlesPoint) {
    CGRect rect = layout->boxes[b].rect;
    OSCPlacedHandle *placed = &layout->handles[layout->handleCount++];
    placed->target = OSCTarget(layout->boxes[b].part, OSCHandleBody);
    placed->box = b;
    placed->centre = [self canvasFromFrame:CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect)) frame:layout->frame];
    placed->outward = CGPointZero;
    placed->axis = CGPointMake(1, 0);
    placed->length = placed->thickness = OSCCornerHandleDiameter * scale;
    return;
  }
  CGPoint across = Offset(c[0], c[1]), up = Offset(c[0], c[3]);
  CGFloat width = hypot(across.x, across.y), height = hypot(up.x, up.y);
  CGPoint acrossUnit = Unit(across), upUnit = Unit(up);
  CGFloat minimumSide = OSCSideHandleMinimumSide * scale;
  for (OSCHandle handle = OSCHandleBottomLeft; handle <= OSCHandleLeft; ++handle) {
    BOOL corner = OSCHandleIsCorner(handle), leftRight = handle == OSCHandleLeft || handle == OSCHandleRight;
    BOOL show = corner ? (shown & OSCHandlesCorners) != 0
                       : leftRight ? (shown & OSCHandlesLeftRight) && height >= minimumSide
                                   : (shown & OSCHandlesTopBottom) && width >= minimumSide;
    if (!show) continue;
    CGPoint unit = OSCHandleUnitPosition(handle);
    OSCPlacedHandle *placed = &layout->handles[layout->handleCount++];
    placed->target = OSCTarget(layout->boxes[b].part, handle);
    placed->box = b;
    placed->centre = CGPointMake(c[0].x + across.x * unit.x + up.x * unit.y, c[0].y + across.y * unit.x + up.y * unit.y);
    // Which way the handle moves, from the box's own axes rather than from its
    // centre: a wide box's corner lies nearly level with its centre, which
    // picked a sideways cursor for a corner.
    CGFloat sideways = 2 * unit.x - 1, upward = 2 * unit.y - 1;
    placed->outward = CGPointMake(acrossUnit.x * sideways + upUnit.x * upward, acrossUnit.y * sideways + upUnit.y * upward);
    // A side's pill lies along its side.
    placed->axis = corner ? CGPointMake(1, 0) : leftRight ? upUnit : acrossUnit;
    placed->length = (corner ? OSCCornerHandleDiameter : OSCSideHandleLength) * scale;
    placed->thickness = (corner ? OSCCornerHandleDiameter : OSCSideHandleThickness) * scale;
  }
}

- (NSInteger)targetAtCanvas:(CGPoint)canvas atTime:(CMTime)time {
  OSCLayout layout;
  [self layout:&layout atTime:time];
  if (!layout.boxCount) return OSCPartNone;
  CGFloat reach = OSCHandleHitReach * [self screenScale];
  CGPoint point = [self frameFromCanvas:canvas frame:layout.frame];
  for (NSUInteger b = layout.boxCount; b-- > 0;) {
    for (NSUInteger h = 0; h < layout.handleCount; ++h) {
      const OSCPlacedHandle *handle = &layout.handles[h];
      if (handle->box == b &&
          ControlCapsuleDistance(canvas, handle->centre, handle->axis, handle->length, handle->thickness) <= reach)
        return handle->target;
    }
    // A point is grabbed by its disc alone.
    if (!(layout.boxes[b].handles & OSCHandlesPoint) && CGRectContainsPoint(layout.boxes[b].rect, point))
      return OSCTarget(layout.boxes[b].part, OSCHandleBody);
  }
  return OSCPartNone;
}

// A handle's cursor points the way it moves on screen, so it stays right on a
// layer the host has turned or flipped.
- (NSCursor *)cursorForTarget:(NSInteger)target pressed:(BOOL)pressed atTime:(CMTime)time {
  if (target == OSCPartNone || target == OSCTargetOutside) return NSCursor.arrowCursor;
  if (OSCTargetHandle(target) == OSCHandleBody) return [self cursorForBodyOfPart:OSCTargetPart(target) pressed:pressed];
  OSCLayout layout;
  [self layout:&layout atTime:time];
  for (NSUInteger h = 0; h < layout.handleCount; ++h) {
    if (layout.handles[h].target != target) continue;
    static const NSCursorFrameResizePosition positions[8] = {
        NSCursorFrameResizePositionRight,      NSCursorFrameResizePositionTopRight, NSCursorFrameResizePositionTop,
        NSCursorFrameResizePositionTopLeft,    NSCursorFrameResizePositionLeft,     NSCursorFrameResizePositionBottomLeft,
        NSCursorFrameResizePositionBottom,     NSCursorFrameResizePositionBottomRight,
    };
    NSCursorFrameResizePosition position = positions[ControlCompassPoint(layout.handles[h].outward)];
    return [NSCursor frameResizeCursorFromPosition:position inDirections:NSCursorFrameResizeDirectionsAll];
  }
  return NSCursor.arrowCursor;
}

@end
