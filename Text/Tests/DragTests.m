/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TextDrag.h"
#import "TextParameters.h"

#import <assert.h>
#import <stdio.h>

static const CGSize Frame = {1920, 1080};
static NSString *const Words = @"Text in two\nlines";

static TextStyle *StyleOf(TextGeometry geometry) {
  return [[TextStyle alloc] initWithFontName:@"Helvetica Neue"
                                        size:geometry.size
                                      colour:(TextColour){1, 1, 1, 1}
                                 lineSpacing:geometry.lineSpacing
                                    tracking:0];
}

static CGRect BoxOf(TextGeometry geometry) {
  return [TextLayout layoutWithText:Words style:StyleOf(geometry) frame:Frame placement:geometry.placement].box;
}

static TextGeometry Drag(TextGeometry start, OSCHandle handle, CGPoint delta, BOOL fromCentre) {
  return TextDragGeometry(start, BoxOf(start), 0, handle, delta, Frame, fromCentre);
}

static BOOL Near(CGFloat a, CGFloat b, CGFloat tolerance) {
  return fabs(a - b) <= tolerance;
}

static TextGeometry Geometry(CGFloat size, CGFloat width, TextAlignment alignment, TextAnchor anchor) {
  return (TextGeometry){size, 0, {{0.5, 0.5}, width, alignment, anchor}};
}

static const TextGeometry Start = {100, 0, {{0.5, 0.5}, 0, TextAlignmentCentre, TextAnchorMiddle}};

// The body moves the text by the pointer's offset and changes nothing else.
static void testBodyMovesTheText(void) {
  TextGeometry moved = Drag(Start, OSCHandleBody, CGPointMake(192, -108), NO);
  assert(Near(moved.placement.position.x, 0.6, 1e-9) && Near(moved.placement.position.y, 0.4, 1e-9));
  assert(moved.size == 100 && moved.placement.width == 0);
}

// Dragging a corner out scales the text and leaves the opposite corner where
// it was, to within the pixel the layout rounds to, under every alignment and
// anchor: Position follows the box's anchor point.
static void testCornerKeepsTheOppositeCorner(void) {
  for (TextAlignment alignment = TextAlignmentLeft; alignment <= TextAlignmentRight; ++alignment)
    for (TextAnchor anchor = TextAnchorTop; anchor <= TextAnchorBottom; ++anchor) {
      TextGeometry start = Geometry(100, 0, alignment, anchor);
      CGRect before = BoxOf(start);
      TextGeometry scaled =
          Drag(start, OSCHandleTopRight, CGPointMake(CGRectGetWidth(before), CGRectGetHeight(before)), NO);
      assert(Near(scaled.size, 200, 1e-9) && scaled.placement.width == 0);
      CGRect after = BoxOf(scaled);
      assert(Near(CGRectGetMinX(after), CGRectGetMinX(before), 2) && Near(CGRectGetMinY(after), CGRectGetMinY(before), 2));
      assert(Near(CGRectGetWidth(after), 2 * CGRectGetWidth(before), 3));
    }
}

// Only the pointer's movement along the diagonal counts, so a sideways
// wobble does not change the size.
static void testCornerScalesAlongItsDiagonal(void) {
  CGRect box = BoxOf(Start);
  CGPoint across = CGPointMake(-CGRectGetHeight(box), CGRectGetWidth(box));
  TextGeometry wobbled = Drag(Start, OSCHandleTopRight, CGPointMake(across.x * 0.1, across.y * 0.1), NO);
  assert(Near(wobbled.size, 100, 1e-9));
}

// With Option the centre stays put; a set width and line spacing scale with
// the text. A left-aligned, top-anchored box moves Position with its corner.
static void testOptionScalesFromTheCentre(void) {
  TextGeometry start = {100, 30, {{0.25, 0.75}, 600, TextAlignmentLeft, TextAnchorTop}};
  CGRect box = BoxOf(start);
  TextGeometry scaled =
      Drag(start, OSCHandleBottomLeft, CGPointMake(CGRectGetWidth(box) / 4, CGRectGetHeight(box) / 4), YES);
  assert(Near(scaled.size, 50, 1e-9) && Near(scaled.placement.width, 300, 1e-9) && Near(scaled.lineSpacing, 15, 1e-9));
  CGRect after = BoxOf(scaled);
  assert(Near(CGRectGetMidX(after), CGRectGetMidX(box), 2) && Near(CGRectGetMidY(after), CGRectGetMidY(box), 2));
  assert(Near(scaled.placement.position.x * Frame.width, CGRectGetMinX(after), 0.01));
}

// A side sets the width from the box's own when none is set, keeping the
// opposite side still whatever the alignment; the left side with Option grows
// both ways. The vertical anchor keeps its edge as the lines reflow.
static void testSidesSetTheWidth(void) {
  for (TextAlignment alignment = TextAlignmentLeft; alignment <= TextAlignmentRight; ++alignment) {
    TextGeometry start = Geometry(100, 0, alignment, TextAnchorBottom);
    CGRect before = BoxOf(start);
    TextGeometry widened = Drag(start, OSCHandleRight, CGPointMake(100, 37), NO);
    assert(Near(widened.placement.width, CGRectGetWidth(before) + 100, 1e-9) && widened.size == 100);
    CGRect after = BoxOf(widened);
    assert(Near(CGRectGetMinX(after), CGRectGetMinX(before), 1e-6) && Near(CGRectGetMinY(after), CGRectGetMinY(before), 1e-6));
  }
  TextGeometry set = Geometry(100, 800, TextAlignmentCentre, TextAnchorMiddle);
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

// With a background padding the box, a corner drag keeps the padded box's
// opposite corner still and its dragged corner under the pointer, the
// padding scaling with the type.
static void testPaddedCornersFollowThePointer(void) {
  const CGFloat ems = 0.3;
  CGFloat padding = ems * Start.size;
  CGRect box = BoxOf(Start), padded = CGRectInset(box, -padding, -padding);
  // Along the diagonal from the pivot, so the whole move counts.
  CGPoint delta = CGPointMake(CGRectGetWidth(padded) * 0.25, CGRectGetHeight(padded) * 0.25);
  TextGeometry scaled = TextDragGeometry(Start, box, padding, OSCHandleTopRight, delta, Frame, NO);
  CGFloat grown = ems * scaled.size;
  CGRect after = CGRectInset(BoxOf(scaled), -grown, -grown);
  assert(Near(CGRectGetMinX(after), CGRectGetMinX(padded), 1) && Near(CGRectGetMinY(after), CGRectGetMinY(padded), 1));
  assert(Near(CGRectGetMaxX(after), CGRectGetMaxX(padded) + delta.x, 1) &&
         Near(CGRectGetMaxY(after), CGRectGetMaxY(padded) + delta.y, 1));
}

int main(void) {
  @autoreleasepool {
    testPaddedCornersFollowThePointer();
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
