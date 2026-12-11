/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TextDrag.h"
#import "TextParameters.h"

#import <assert.h>
#import <stdio.h>

static const CGSize Frame = {1920, 1080};
static NSString *const Words = @"Text in two\nlines";

static TextStyle *StyleOfSize(CGFloat size) {
  return [[TextStyle alloc] initWithFontName:@"Helvetica Neue" size:size colour:(TextColour){1, 1, 1, 1}];
}

static CGRect BoxOf(TextGeometry geometry) {
  return TextLayoutBox(Words, StyleOfSize(geometry.size), Frame, geometry.placement);
}

static TextGeometry Drag(TextGeometry start, OSCHandle handle, CGPoint delta, BOOL fromCentre) {
  return TextDragGeometry(start, BoxOf(start), handle, delta, Frame, fromCentre);
}

static BOOL Near(CGFloat a, CGFloat b, CGFloat tolerance) {
  return fabs(a - b) <= tolerance;
}

static const TextGeometry Start = {100, {{0.5, 0.5}, 0}};

// The body moves the text by the pointer's offset and changes nothing else.
static void testBodyMovesTheText(void) {
  TextGeometry moved = Drag(Start, OSCHandleBody, CGPointMake(192, -108), NO);
  assert(Near(moved.placement.position.x, 0.6, 1e-9) && Near(moved.placement.position.y, 0.4, 1e-9));
  assert(moved.size == 100 && moved.placement.width == 0);
}

// Dragging the top-right corner out scales the text and leaves the
// bottom-left corner where it was, to within the pixel the layout rounds to.
static void testCornerKeepsTheOppositeCorner(void) {
  CGRect before = BoxOf(Start);
  TextGeometry scaled = Drag(Start, OSCHandleTopRight, CGPointMake(CGRectGetWidth(before), CGRectGetHeight(before)), NO);
  assert(Near(scaled.size, 200, 1e-9) && scaled.placement.width == 0);
  CGRect after = BoxOf(scaled);
  assert(Near(CGRectGetMinX(after), CGRectGetMinX(before), 2) && Near(CGRectGetMinY(after), CGRectGetMinY(before), 2));
  assert(Near(CGRectGetWidth(after), 2 * CGRectGetWidth(before), 3));
}

// Only the pointer's movement along the diagonal counts, so a sideways
// wobble does not change the size.
static void testCornerScalesAlongItsDiagonal(void) {
  CGRect box = BoxOf(Start);
  CGPoint across = CGPointMake(-CGRectGetHeight(box), CGRectGetWidth(box));
  TextGeometry wobbled = Drag(Start, OSCHandleTopRight, CGPointMake(across.x * 0.1, across.y * 0.1), NO);
  assert(Near(wobbled.size, 100, 1e-9));
}

// With Option the centre stays put, and a set width scales with the text.
static void testOptionScalesFromTheCentre(void) {
  TextGeometry start = {100, {{0.25, 0.75}, 600}};
  CGRect box = BoxOf(start);
  TextGeometry scaled = Drag(start, OSCHandleBottomLeft, CGPointMake(CGRectGetWidth(box) / 4, CGRectGetHeight(box) / 4), YES);
  assert(Near(scaled.size, 50, 1e-9) && Near(scaled.placement.width, 300, 1e-9));
  assert(scaled.placement.position.x == 0.25 && scaled.placement.position.y == 0.75);
}

// The right side sets the width from the box's own when none is set, keeping
// the left side still; the left side with Option grows both ways.
static void testSidesSetTheWidth(void) {
  CGRect before = BoxOf(Start);
  TextGeometry widened = Drag(Start, OSCHandleRight, CGPointMake(100, 37), NO);
  assert(Near(widened.placement.width, CGRectGetWidth(before) + 100, 1e-9) && widened.size == 100);
  CGRect after = BoxOf(widened);
  assert(Near(CGRectGetMinX(after), CGRectGetMinX(before), 1e-6) && widened.placement.position.y == 0.5);

  TextGeometry set = {100, {{0.5, 0.5}, 800}};
  TextGeometry both = Drag(set, OSCHandleLeft, CGPointMake(-50, 0), YES);
  assert(both.placement.width == 900 && both.placement.position.x == 0.5);
}

// Dragging past the anchor or the opposite side stops at the smallest size
// and width the parameters allow, never flipping the text.
static void testDragsStayInRange(void) {
  CGRect box = BoxOf(Start);
  TextGeometry crushed = Drag(Start, OSCHandleTopRight, CGPointMake(-3 * CGRectGetWidth(box), -3 * CGRectGetHeight(box)), NO);
  assert(crushed.size == TextSizeMinimum);
  TextGeometry narrowest = Drag(Start, OSCHandleRight, CGPointMake(-5000, 0), NO);
  assert(narrowest.placement.width == TextWidthMinimum);
  TextGeometry widest = Drag(Start, OSCHandleRight, CGPointMake(50000, 0), NO);
  assert(widest.placement.width == TextWidthMaximum);
}

int main(void) {
  @autoreleasepool {
    testBodyMovesTheText();
    testCornerKeepsTheOppositeCorner();
    testCornerScalesAlongItsDiagonal();
    testOptionScalesFromTheCentre();
    testSidesSetTheWidth();
    testDragsStayInRange();
  }
  puts("DragTests passed");
  return 0;
}
