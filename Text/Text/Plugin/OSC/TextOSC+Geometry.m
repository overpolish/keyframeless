/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC_Private.h"

#import "TextLayout.h"
#import "TextParameters.h"

// Space between the text and the box, in screen points. The host shows the
// picture a render behind the control while the canvas zooms
// (docs/host/rendering.md), so a box that hugs the glyphs lets an edge such
// as a T's bar cross the line until the render catches up.
static const CGFloat TextOSCPadding = 6;

@implementation TextOSC (Geometry)

// The host's API objects are per-callback proxies, so each call asks again
// rather than keeping one (docs/host/on-screen-controls.md).
- (id<FxOnScreenControlAPI_v4>)oscAPI {
  return [self.apiManager apiForProtocol:@protocol(FxOnScreenControlAPI_v4)];
}

- (CGSize)frameSize {
  NSUInteger width = 0, height = 0;
  double aspect = 1;
  [[self oscAPI] objectWidth:&width height:&height pixelAspectRatio:&aspect];
  return CGSizeMake(width, height);
}

- (BOOL)readText:(NSString **)text position:(CGPoint *)position atTime:(CMTime)time {
  id<FxParameterRetrievalAPI_v6> get = [self.apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  double x = 0.5, y = 0.5;
  if (!get || ![get getStringParameterValue:text fromParameter:TextParameterString] ||
      ![get getXValue:&x YValue:&y fromParameter:TextParameterPosition atTime:time])
    return NO;
  *position = CGPointMake(x, y);
  return YES;
}

// Object space is the frame normalized to 0...1 from its bottom-left corner.
- (CGPoint)canvasFromFrame:(CGPoint)point frame:(CGSize)frame {
  CGPoint canvas = CGPointZero;
  [[self oscAPI] convertPointFromSpace:kFxDrawingCoordinates_OBJECT
                                 fromX:point.x / frame.width
                                 fromY:point.y / frame.height
                               toSpace:kFxDrawingCoordinates_CANVAS
                                   toX:&canvas.x
                                   toY:&canvas.y];
  return canvas;
}

- (CGPoint)frameFromCanvas:(CGPoint)canvas frame:(CGSize)frame {
  CGPoint object = CGPointZero;
  [[self oscAPI] convertPointFromSpace:kFxDrawingCoordinates_CANVAS
                                 fromX:canvas.x
                                 fromY:canvas.y
                               toSpace:kFxDrawingCoordinates_OBJECT
                                   toX:&object.x
                                   toY:&object.y];
  return CGPointMake(object.x * frame.width, object.y * frame.height);
}

- (CGRect)boxAtTime:(CMTime)time frame:(CGSize *)frame {
  *frame = [self frameSize];
  NSString *text = nil;
  CGPoint position;
  if (frame->width <= 0 || frame->height <= 0 || ![self readText:&text position:&position atTime:time])
    return CGRectNull;
  CGRect box = TextLayoutBox(text ?: @"", *frame, position);
  if (CGRectIsNull(box) || CGRectIsEmpty(box)) return box;
  // Canvas pixels per frame pixel along each side of the box, which takes in
  // the canvas zoom and any scale on the layer.
  CGPoint origin = [self canvasFromFrame:box.origin frame:*frame];
  CGPoint right = [self canvasFromFrame:CGPointMake(CGRectGetMaxX(box), CGRectGetMinY(box)) frame:*frame];
  CGPoint top = [self canvasFromFrame:CGPointMake(CGRectGetMinX(box), CGRectGetMaxY(box)) frame:*frame];
  CGFloat across = hypot(right.x - origin.x, right.y - origin.y) / CGRectGetWidth(box);
  CGFloat up = hypot(top.x - origin.x, top.y - origin.y) / CGRectGetHeight(box);
  if (across <= 0 || up <= 0) return box;
  CGFloat padding = TextOSCPadding * ([[self oscAPI] backingScaleFactor] ?: 1);
  return CGRectInset(box, -padding / across, -padding / up);
}

@end
