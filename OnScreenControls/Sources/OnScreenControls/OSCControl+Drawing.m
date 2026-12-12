/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "OSCControl_Private.h"

#import "OSCDrawing.h"
#import "OSCTokens.h"
#import "RSMetal.h"

static simd_float2 Float2(CGPoint point) {
  return (simd_float2){(float)point.x, (float)point.y};
}

@implementation OSCControl (Drawing)

// A mark's corners on the canvas. A caret is the line up the rect's left edge
// widened to OSCCaretWidth on screen, across its own direction, so it keeps
// its width at any zoom and on a turned layer.
- (void)fillOfMark:(OSCMark)mark frame:(CGSize)frame scale:(CGFloat)scale into:(OSCFillShape *)fill {
  CGRect rect = mark.rect;
  if (mark.kind == OSCMarkCaret) {
    CGPoint bottom = [self canvasFromFrame:CGPointMake(CGRectGetMinX(rect), CGRectGetMinY(rect)) frame:frame];
    CGPoint top = [self canvasFromFrame:CGPointMake(CGRectGetMinX(rect), CGRectGetMaxY(rect)) frame:frame];
    CGFloat length = hypot(top.x - bottom.x, top.y - bottom.y), half = OSCCaretWidth * scale / 2;
    CGPoint side = length > 0 ? CGPointMake((top.y - bottom.y) / length * half, -(top.x - bottom.x) / length * half)
                              : CGPointMake(half, 0);
    fill->corners[0] = Float2(CGPointMake(bottom.x - side.x, bottom.y - side.y));
    fill->corners[1] = Float2(CGPointMake(bottom.x + side.x, bottom.y + side.y));
    fill->corners[2] = Float2(CGPointMake(top.x + side.x, top.y + side.y));
    fill->corners[3] = Float2(CGPointMake(top.x - side.x, top.y - side.y));
    fill->colour = OSCCaretColour;
    return;
  }
  CGPoint corners[4] = {{CGRectGetMinX(rect), CGRectGetMinY(rect)}, {CGRectGetMaxX(rect), CGRectGetMinY(rect)},
                        {CGRectGetMaxX(rect), CGRectGetMaxY(rect)}, {CGRectGetMinX(rect), CGRectGetMaxY(rect)}};
  for (int c = 0; c < 4; ++c) fill->corners[c] = Float2([self canvasFromFrame:corners[c] frame:frame]);
  fill->colour = OSCSelectionColour;
}

- (void)drawIntoTexture:(id<MTLTexture>)texture metal:(RSMetal *)metal atTime:(CMTime)time {
  OSCLayout layout;
  [self layout:&layout atTime:time];
  float scale = (float)[self screenScale];
  // Pressing keeps the active colour, so a drag changes only the cursor.
  NSInteger active = self.draggedTarget ?: self.hoveredTarget;
  OSCBoxShape boxes[OSCMaximumBoxes];
  NSUInteger outlined = 0;
  for (NSUInteger b = 0; b < layout.boxCount; ++b) {
    // A point draws its disc and no outline.
    if (layout.boxes[b].handles & OSCHandlesPoint) continue;
    OSCBoxShape *shape = &boxes[outlined++];
    for (int c = 0; c < 4; ++c) shape->corners[c] = Float2(layout.corners[b][c]);
    shape->lineWidth = OSCLineWidth * scale;
    shape->edgeWidth = OSCEdgeWidth * scale;
    shape->cornerRadius = layout.boxes[b].handles & OSCHandlesCorners ? 0 : OSCCornerRadius * scale;
    shape->edgeColour = OSCEdgeColour;
    BOOL body = active == OSCTarget(layout.boxes[b].part, OSCHandleBody);
    shape->lineColour = body ? OSCActiveColour : OSCLineColour;
  }
  OSCHandleShape handles[OSCMaximumHandles];
  for (NSUInteger h = 0; h < layout.handleCount; ++h) {
    const OSCPlacedHandle *placed = &layout.handles[h];
    handles[h] = (OSCHandleShape){
        .centre = Float2(placed->centre),
        .axis = Float2(placed->axis),
        .length = (float)placed->length,
        .thickness = (float)placed->thickness,
        .edgeWidth = OSCEdgeWidth * scale,
        .fillColour = placed->target == active ? OSCActiveColour : OSCLineColour,
        .edgeColour = OSCEdgeColour,
    };
  }
  OSCMark marks[OSCMaximumMarks];
  NSUInteger markCount = layout.frame.width > 0 && layout.frame.height > 0
                             ? MIN([self marks:marks capacity:OSCMaximumMarks atTime:time], (NSUInteger)OSCMaximumMarks)
                             : 0;
  OSCFillShape fills[OSCMaximumMarks];
  for (NSUInteger m = 0; m < markCount; ++m) [self fillOfMark:marks[m] frame:layout.frame scale:scale into:&fills[m]];
  OSCDrawControls(metal, texture, boxes, outlined, handles, layout.handleCount, fills, markCount);
}

@end
