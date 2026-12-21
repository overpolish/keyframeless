/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICKeyframeControls.h"

// Measured from Final Cut Pro's inspector at eight times: each glyph sits in
// an 18-point square, the diamond 11.2 points across with a fine outline,
// the arrows a chevron 2.6 points thick beside a thin arrow.
static const CGFloat ICGlyph = 18, ICGlyphStep = 20, ICDiamondHalf = 5.6, ICOutline = 1.25;

static NSColor *ICGrey(CGFloat white) {
  return [NSColor colorWithSRGBRed:white green:white blue:white alpha:1];
}

// The inspector's colours: the outline of a parameter between keyframes, a
// glyph at rest, under the pointer and pressed, the marks inside a filled
// diamond, and the amber of a keyframe at the playhead.
static NSColor *ICDark(void) { return ICGrey(0.094); }
static NSColor *ICRest(void) { return ICGrey(0.47); }
static NSColor *ICLit(void) { return ICGrey(0.69); }
static NSColor *ICPressed(void) { return ICGrey(0.41); }
static NSColor *ICMark(void) { return ICGrey(0.19); }
static NSColor *ICAmber(void) { return [NSColor colorWithSRGBRed:0.973 green:0.753 blue:0 alpha:1]; }

static NSBezierPath *ICDiamond(NSPoint centre, CGFloat half) {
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
// between two halves that differ.
static const CGFloat ICWideScale = 5 / 4.625, ICHalfGap = 0.3;

static NSBezierPath *ICShape(ICKeyframeEdge edge, NSPoint centre, CGFloat half) {
  CGFloat wide = half * ICWideScale;
  NSRect box = NSMakeRect(centre.x - wide, centre.y - wide, 2 * wide, 2 * wide);
  switch (edge) {
  case ICKeyframeEdgeRound:
    return [NSBezierPath bezierPathWithOvalInRect:box];
  case ICKeyframeEdgeSquare:
    return [NSBezierPath bezierPathWithRect:box];
  case ICKeyframeEdgePoint:
    break;
  }
  return ICDiamond(centre, half);
}

// Fills the keyframe glyph about `centre`, or strokes it `width` wide: its
// left half `arrival`'s shape, its right half `departure`'s.
static void ICKeyframe(NSPoint centre, CGFloat half, ICKeyframeEdge arrival, ICKeyframeEdge departure, CGFloat width) {
  CGFloat reach = half * ICWideScale + width + 1;
  for (NSInteger side = 0; side < 2; ++side) {
    [NSGraphicsContext saveGraphicsState];
    CGFloat gap = arrival == departure ? 0 : ICHalfGap;
    NSRectClip(side ? NSMakeRect(centre.x + gap, centre.y - reach, reach, 2 * reach)
                    : NSMakeRect(centre.x - reach, centre.y - reach, reach - gap, 2 * reach));
    NSBezierPath *path = ICShape(side ? departure : arrival, centre, half);
    if (width > 0) {
      path.lineWidth = width;
      [path stroke];
    } else {
      [path fill];
    }
    [NSGraphicsContext restoreGraphicsState];
  }
}

// A plus, or a minus without its upright, inside the diamond.
static void ICMarkSign(NSPoint centre, BOOL plus, NSColor *colour) {
  [colour setFill];
  NSRectFill(NSMakeRect(centre.x - 2.6, centre.y - 0.65, 5.2, 1.3));
  if (plus) NSRectFill(NSMakeRect(centre.x - 0.65, centre.y - 2.6, 1.3, 5.2));
}

// The previous arrow, or mirrored the next, in the glyph square at `x`.
static void ICArrow(CGFloat x, BOOL next, NSColor *colour) {
  CGFloat (^at)(CGFloat) = ^CGFloat(CGFloat offset) {
    return x + (next ? ICGlyph - offset : offset);
  };
  NSBezierPath *chevron = [NSBezierPath bezierPath];
  [chevron moveToPoint:NSMakePoint(at(9.6), 4.4)];
  [chevron lineToPoint:NSMakePoint(at(5.0), 9)];
  [chevron lineToPoint:NSMakePoint(at(9.6), 13.6)];
  chevron.lineWidth = 2.6;
  NSBezierPath *arrow = [NSBezierPath bezierPath];
  [arrow moveToPoint:NSMakePoint(at(13.8), 9)];
  [arrow lineToPoint:NSMakePoint(at(9.8), 9)];
  [arrow moveToPoint:NSMakePoint(at(12.0), 6.8)];
  [arrow lineToPoint:NSMakePoint(at(9.8), 9)];
  [arrow lineToPoint:NSMakePoint(at(12.0), 11.2)];
  arrow.lineWidth = 0.9;
  [colour setStroke];
  [chevron stroke];
  [arrow stroke];
}

@implementation ICKeyframeControls {
  // The part under the pointer and the part pressed, or -1.
  NSInteger _hovered, _pressed;
}

- (instancetype)initWithFrame:(NSRect)frame {
  if (!(self = [super initWithFrame:frame])) return nil;
  _hovered = _pressed = -1;
  return self;
}

- (BOOL)isFlipped {
  return YES;
}

- (NSSize)intrinsicContentSize {
  return NSMakeSize(ICKeyframeControlsWidth, ICKeyframeControlsHeight);
}

// The panel this sits in may not be key yet.
- (BOOL)acceptsFirstMouse:(NSEvent *)__unused event {
  return YES;
}

- (void)setState:(ICKeyframeState)state {
  _state = state;
  self.needsDisplay = YES;
}

- (void)setHasPrevious:(BOOL)hasPrevious {
  _hasPrevious = hasPrevious;
  self.needsDisplay = YES;
}

- (void)setHasNext:(BOOL)hasNext {
  _hasNext = hasNext;
  self.needsDisplay = YES;
}

- (void)setArrival:(ICKeyframeEdge)arrival {
  _arrival = arrival;
  self.needsDisplay = YES;
}

- (void)setDeparture:(ICKeyframeEdge)departure {
  _departure = departure;
  self.needsDisplay = YES;
}

- (void)setRevealed:(BOOL)revealed {
  _revealed = revealed;
  self.needsDisplay = YES;
}

- (BOOL)showsPart:(ICKeyframePart)part {
  switch (part) {
  case ICKeyframePartPrevious:
    return _state != ICKeyframeStateNone && _hasPrevious;
  case ICKeyframePartNext:
    return _state != ICKeyframeStateNone && _hasNext;
  case ICKeyframePartDiamond:
    return YES;
  }
  return NO;
}

- (void)pressPart:(ICKeyframePart)part {
  if ([self showsPart:part] && self.onPress) self.onPress(part);
}

- (NSInteger)partAt:(NSPoint)point {
  CGFloat y = (NSHeight(self.bounds) - ICGlyph) / 2;
  for (NSInteger part = ICKeyframePartPrevious; part <= ICKeyframePartDiamond; ++part)
    if (NSPointInRect(point, NSMakeRect(part * ICGlyphStep, y, ICGlyph, ICGlyph))) return part;
  return -1;
}

- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  for (NSTrackingArea *area in self.trackingAreas) [self removeTrackingArea:area];
  [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect
                                                     options:NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited |
                                                             NSTrackingActiveAlways | NSTrackingInVisibleRect
                                                       owner:self
                                                    userInfo:nil]];
}

- (void)hover:(NSInteger)part {
  if (part == _hovered) return;
  _hovered = part;
  self.needsDisplay = YES;
}

- (void)mouseMoved:(NSEvent *)event {
  [self hover:[self partAt:[self convertPoint:event.locationInWindow fromView:nil]]];
}

- (void)mouseExited:(NSEvent *)__unused event {
  [self hover:-1];
}

// A right click on the diamond, or a Control-click, opens the menu the owner
// gives for its keyframe, as Final Cut Pro's Video Animation does for one.
- (NSMenu *)menuForEvent:(NSEvent *)event {
  if (!self.diamondMenu || [self partAt:[self convertPoint:event.locationInWindow fromView:nil]] != ICKeyframePartDiamond) return nil;
  return self.diamondMenu();
}

// Popped as a pop-up button pops its menu rather than as a context menu,
// whose item images did not show in Final Cut Pro.
- (BOOL)popUpMenuFor:(NSEvent *)event {
  NSMenu *menu = [self menuForEvent:event];
  if (!menu) return NO;
  [menu popUpMenuPositioningItem:nil atLocation:[self convertPoint:event.locationInWindow fromView:nil] inView:self];
  return YES;
}

- (void)rightMouseDown:(NSEvent *)event {
  if (![self popUpMenuFor:event]) [super rightMouseDown:event];
}

- (void)mouseDown:(NSEvent *)event {
  if (event.modifierFlags & NSEventModifierFlagControl && [self popUpMenuFor:event]) return;
  _pressed = [self partAt:[self convertPoint:event.locationInWindow fromView:nil]];
  self.needsDisplay = YES;
}

- (void)mouseUp:(NSEvent *)event {
  NSInteger part = _pressed;
  _pressed = -1;
  self.needsDisplay = YES;
  if (part >= 0 && part == [self partAt:[self convertPoint:event.locationInWindow fromView:nil]]) [self pressPart:part];
}

- (NSColor *)arrowColour:(ICKeyframePart)part {
  return _pressed == part ? ICPressed() : _hovered == part ? ICLit() : ICRest();
}

- (void)drawRect:(NSRect)__unused dirty {
  CGFloat y = (NSHeight(self.bounds) - ICGlyph) / 2;
  NSAffineTransform *centre = [NSAffineTransform transform];
  [centre translateXBy:0 yBy:y];
  [NSGraphicsContext saveGraphicsState];
  [centre concat];
  if ([self showsPart:ICKeyframePartPrevious]) ICArrow(0, NO, [self arrowColour:ICKeyframePartPrevious]);
  if ([self showsPart:ICKeyframePartNext]) ICArrow(ICGlyphStep, YES, [self arrowColour:ICKeyframePartNext]);
  if ([self showsPart:ICKeyframePartDiamond]) [self drawDiamondAt:NSMakePoint(2 * ICGlyphStep + ICGlyph / 2, ICGlyph / 2)];
  [NSGraphicsContext restoreGraphicsState];
}

// At rest the diamond shows the state; with the pointer over the parameter's
// row, and pressed, it shows what a click does, a plus to add a keyframe or a
// minus to delete one.
- (void)drawDiamondAt:(NSPoint)middle {
  BOOL hovered = _hovered == ICKeyframePartDiamond || _revealed, pressed = _pressed == ICKeyframePartDiamond;
  NSBezierPath *outline = ICDiamond(middle, ICDiamondHalf - ICOutline / 2);
  outline.lineWidth = ICOutline;
  NSBezierPath *filled = ICDiamond(middle, ICDiamondHalf);
  if (_state == ICKeyframeStateOn) {
    if (pressed) {
      [ICRest() setStroke];
      ICKeyframe(middle, ICDiamondHalf - ICOutline / 2, _arrival, _departure, ICOutline);
      ICMarkSign(middle, NO, ICRest());
    } else if (hovered) {
      [ICLit() setFill];
      ICKeyframe(middle, ICDiamondHalf, _arrival, _departure, 0);
      ICMarkSign(middle, NO, ICMark());
    } else {
      [ICAmber() setFill];
      ICKeyframe(middle, ICDiamondHalf, _arrival, _departure, 0);
    }
    return;
  }
  if (pressed) {
    [ICRest() setFill];
    [filled fill];
    ICMarkSign(middle, YES, ICMark());
  } else if (hovered) {
    [ICLit() setStroke];
    [outline stroke];
    ICMarkSign(middle, YES, ICLit());
  } else {
    [ICDark() setStroke];
    [outline stroke];
  }
}

@end
