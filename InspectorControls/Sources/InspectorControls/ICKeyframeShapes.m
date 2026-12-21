/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICKeyframeShapes.h"

NSBezierPath *ICKeyframeDiamond(NSPoint centre, CGFloat half) {
  NSBezierPath *path = [NSBezierPath bezierPath];
  [path moveToPoint:NSMakePoint(centre.x, centre.y - half)];
  [path lineToPoint:NSMakePoint(centre.x + half, centre.y)];
  [path lineToPoint:NSMakePoint(centre.x, centre.y + half)];
  [path lineToPoint:NSMakePoint(centre.x - half, centre.y)];
  [path closePath];
  return path;
}

// Final Cut Pro draws a round or square half a little wider than the
// diamond's, 5 points to its 4.625 in Video Animation, and leaves a fine gap
// between two halves that differ. The shapes of its own, for transitions and
// motion Final Cut Pro has no glyph for, take the same width.
static const CGFloat ICWideScale = 5 / 4.625, ICHalfGap = 0.3;

// A shape symmetric left to right, from its right edge's inset from `wide`
// at fractions of its height, bottom to top; each half of it is drawn.
static NSBezierPath *ICEdged(NSPoint centre, CGFloat wide, const CGFloat *insets, NSUInteger count) {
  NSBezierPath *path = [NSBezierPath bezierPath];
  for (NSUInteger i = 0; i < count; ++i) {
    CGFloat y = centre.y - wide + 2 * wide * (CGFloat)i / (CGFloat)(count - 1);
    NSPoint point = NSMakePoint(centre.x + wide - insets[i] * wide, y);
    if (i) [path lineToPoint:point];
    else [path moveToPoint:point];
  }
  for (NSUInteger i = count; i > 0; --i) {
    CGFloat y = centre.y - wide + 2 * wide * (CGFloat)(i - 1) / (CGFloat)(count - 1);
    [path lineToPoint:NSMakePoint(centre.x - wide + insets[i - 1] * wide, y)];
  }
  [path closePath];
  return path;
}

// Round, its edge ringing about its middle as a spring settles: a bump past
// the circle between two dips inside it.
static NSBezierPath *ICSpring(NSPoint centre, CGFloat wide) {
  NSBezierPath *path = [NSBezierPath bezierPath];
  enum { steps = 96 };
  for (NSUInteger i = 0; i <= steps; ++i) {
    CGFloat angle = 2 * M_PI * (CGFloat)i / steps;
    CGFloat side = MIN(fabs(angle), MIN(fabs(angle - M_PI), fabs(angle - 2 * M_PI)));
    CGFloat radius = wide * (0.94 + 0.2 * exp(-pow(side / 0.16, 2)) - 0.12 * exp(-pow((side - 0.42) / 0.14, 2)));
    NSPoint point = NSMakePoint(centre.x + radius * cos(angle), centre.y + radius * sin(angle));
    if (i) [path lineToPoint:point];
    else [path moveToPoint:point];
  }
  [path closePath];
  return path;
}

static NSBezierPath *ICShape(ICKeyframeEdge edge, NSPoint centre, CGFloat half) {
  CGFloat wide = half * ICWideScale;
  NSRect box = NSMakeRect(centre.x - wide, centre.y - wide, 2 * wide, 2 * wide);
  // Two humps, the second smaller, as a bounce settles; a square whose outer
  // edge waves, zigzags evenly, or wanders, as the motion during the hold does.
  CGFloat bounce[25];
  for (NSUInteger i = 0; i < 25; ++i) {
    CGFloat t = (CGFloat)i / 24, first = 0.62;
    bounce[i] = t <= first ? 0.42 * (1 - sin(M_PI * t / first)) : 0.42 - 0.26 * sin(M_PI * (t - first) / (1 - first));
  }
  static const CGFloat wiggle[] = {0, 0.3, 0, 0.3, 0, 0.3, 0, 0.3, 0};
  static const CGFloat handheld[] = {0, 0.16, 0.05, 0.27, 0.1, 0.21, 0.03, 0.15, 0};
  CGFloat wave[17];
  for (NSUInteger i = 0; i < 17; ++i) wave[i] = 0.14 * (1 - cos(2 * M_PI * 2 * (CGFloat)i / 16));
  switch (edge) {
  case ICKeyframeEdgeRound:
    return [NSBezierPath bezierPathWithOvalInRect:box];
  case ICKeyframeEdgeSquare:
    return [NSBezierPath bezierPathWithRect:box];
  case ICKeyframeEdgeSpring:
    return ICSpring(centre, wide);
  case ICKeyframeEdgeBounce:
    return ICEdged(centre, wide, bounce, 25);
  case ICKeyframeEdgeWave:
    return ICEdged(centre, wide, wave, 17);
  case ICKeyframeEdgeWiggle:
    return ICEdged(centre, wide, wiggle, 9);
  case ICKeyframeEdgeHandheld:
    return ICEdged(centre, wide, handheld, 9);
  case ICKeyframeEdgePoint:
    break;
  }
  return ICKeyframeDiamond(centre, half);
}

void ICKeyframeDrawGlyph(NSPoint centre, CGFloat half, ICKeyframeEdge arrival, ICKeyframeEdge departure, CGFloat width) {
  CGFloat reach = half * ICWideScale * 1.3 + width + 1;
  for (NSInteger side = 0; side < 2; ++side) {
    [NSGraphicsContext saveGraphicsState];
    CGFloat gap = arrival == departure ? 0 : ICHalfGap;
    NSRectClip(side ? NSMakeRect(centre.x + gap, centre.y - reach, reach, 2 * reach)
                    : NSMakeRect(centre.x - reach, centre.y - reach, reach - gap, 2 * reach));
    NSBezierPath *path = ICShape(side ? departure : arrival, centre, half);
    path.lineJoinStyle = NSLineJoinStyleRound;
    if (width > 0) {
      path.lineWidth = width;
      [path stroke];
    } else {
      [path fill];
    }
    [NSGraphicsContext restoreGraphicsState];
  }
}
