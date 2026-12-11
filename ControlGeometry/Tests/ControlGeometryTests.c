/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#include "ControlGeometry.h"

#include <assert.h>
#include <math.h>
#include <stdio.h>

static bool near(double a, double b) {
  return fabs(a - b) < 1e-4;
}

// The texture's first row is the canvas's bottom, so the canvas's bottom-left
// corner is the top-left of a Metal pass.
static void testCanvasMapsOntoTheTexture(void) {
  CGSize surface = {200, 100};
  simd_float2 bottomLeft = ControlNormalizedFromCanvas((CGPoint){0, 0}, surface);
  simd_float2 topRight = ControlNormalizedFromCanvas((CGPoint){200, 100}, surface);
  simd_float2 middle = ControlNormalizedFromCanvas((CGPoint){100, 50}, surface);
  assert(near(bottomLeft.x, -1) && near(bottomLeft.y, 1));
  assert(near(topRight.x, 1) && near(topRight.y, -1));
  assert(near(middle.x, 0) && near(middle.y, 0));
}

// The quad reaches `reach` beyond every corner, turned shapes included.
static void testCoveringQuadReachesPastEveryCorner(void) {
  const CGPoint corners[4] = {{50, 20}, {80, 40}, {60, 70}, {30, 50}};
  simd_float2 quad[6];
  ControlCoveringQuad(corners, 5, (CGSize){100, 100}, quad);
  float minX = 1, maxX = -1, minY = 1, maxY = -1;
  for (int i = 0; i < 6; ++i) {
    minX = fminf(minX, quad[i].x);
    maxX = fmaxf(maxX, quad[i].x);
    minY = fminf(minY, quad[i].y);
    maxY = fmaxf(maxY, quad[i].y);
  }
  // Canvas x 25...85 and y 15...75, in normalized coordinates.
  assert(near(minX, -0.5) && near(maxX, 0.7));
  assert(near(maxY, 0.7) && near(minY, -0.5));
}

// At twice the size on screen, a 6 pixel screen margin is 3 frame pixels.
static void testMarginScalesWithTheCanvas(void) {
  CGRect rect = {{10, 20}, {100, 50}};
  CGRect grown = ControlRectWithScreenMargin(rect, (CGPoint){0, 0}, (CGPoint){200, 0}, (CGPoint){0, 100}, 6);
  assert(near(grown.origin.x, 7) && near(grown.origin.y, 17));
  assert(near(grown.size.width, 106) && near(grown.size.height, 56));
}

// A layer squashed in one direction keeps the same margin on screen on both
// sides, and turning it changes nothing.
static void testMarginFollowsAnUnevenTurnedLayer(void) {
  CGRect rect = {{0, 0}, {100, 50}};
  // Width drawn at 1 canvas pixel per frame pixel, height at 4, turned 90 degrees.
  CGRect grown = ControlRectWithScreenMargin(rect, (CGPoint){0, 0}, (CGPoint){0, 100}, (CGPoint){-200, 0}, 8);
  assert(near(CGRectGetWidth(grown), 116) && near(CGRectGetHeight(grown), 54));
}

static void testDegenerateRectsAreLeftAlone(void) {
  CGRect rect = {{0, 0}, {100, 50}};
  CGRect same = ControlRectWithScreenMargin(rect, (CGPoint){5, 5}, (CGPoint){5, 5}, (CGPoint){5, 5}, 6);
  assert(CGRectEqualToRect(same, rect));
  assert(CGRectIsNull(ControlRectWithScreenMargin(CGRectNull, (CGPoint){0, 0}, (CGPoint){1, 0}, (CGPoint){0, 1}, 6)));
}

// A disc measures from its centre; a pill measures from its straight sides
// across it and from its round ends along it, turned with its axis.
static void testCapsuleDistance(void) {
  CGPoint x = {1, 0}, y = {0, 1};
  assert(near(ControlCapsuleDistance((CGPoint){13, 10}, (CGPoint){10, 10}, x, 8, 8), -1));
  assert(near(ControlCapsuleDistance((CGPoint){10, 16}, (CGPoint){10, 10}, x, 8, 8), 2));
  // A 12 by 6 pill lying along y: 3 across to its side, 6 along to its end.
  assert(near(ControlCapsuleDistance((CGPoint){14, 10}, (CGPoint){10, 10}, y, 12, 6), 1));
  assert(near(ControlCapsuleDistance((CGPoint){10, 17}, (CGPoint){10, 10}, y, 12, 6), 1));
  assert(ControlCapsuleDistance((CGPoint){10, 15.5}, (CGPoint){10, 10}, y, 12, 6) < 0);
  assert(ControlCapsuleDistance((CGPoint){15.5, 10}, (CGPoint){10, 10}, y, 12, 6) > 0);
}

static void testCompassPoints(void) {
  assert(ControlCompassPoint((CGPoint){1, 0}) == 0);
  assert(ControlCompassPoint((CGPoint){1, 1}) == 1);
  assert(ControlCompassPoint((CGPoint){0, 2}) == 2);
  assert(ControlCompassPoint((CGPoint){-1, 0.1}) == 4);
  assert(ControlCompassPoint((CGPoint){-1, -0.1}) == 4);
  assert(ControlCompassPoint((CGPoint){0, -1}) == 6);
  assert(ControlCompassPoint((CGPoint){1, -0.9}) == 7);
  assert(ControlCompassPoint((CGPoint){0, 0}) == 0);
}

int main(void) {
  testCanvasMapsOntoTheTexture();
  testCoveringQuadReachesPastEveryCorner();
  testMarginScalesWithTheCanvas();
  testMarginFollowsAnUnevenTurnedLayer();
  testDegenerateRectsAreLeftAlone();
  testCapsuleDistance();
  testCompassPoints();
  puts("ControlGeometryTests passed");
  return 0;
}
