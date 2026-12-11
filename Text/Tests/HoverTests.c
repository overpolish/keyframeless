/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#include "TextOSCHover.h"

#include <assert.h>
#include <math.h>
#include <stdio.h>

static const double D = TextOSCHoverDuration;

static bool near(double a, double b) {
  return fabs(a - b) < 1e-9;
}

// Arriving grows the band to full over the duration, quick off the mark.
static void testArrivingGrowsWithAnEaseOut(void) {
  TextOSCHover hover = TextOSCHoverTurned(TextOSCHoverAt(false, 0), true, 10);
  assert(near(TextOSCHoverLevel(hover, 10), 0));
  assert(TextOSCHoverLevel(hover, 10 + D / 3) > 0.6);
  assert(near(TextOSCHoverLevel(hover, 10 + D), 1));
  assert(near(TextOSCHoverLevel(hover, 10 + 5 * D), 1));
  assert(!TextOSCHoverSettled(hover, 10 + D / 2) && TextOSCHoverSettled(hover, 10 + D));
}

// Leaving runs the band back out to nothing.
static void testLeavingShrinksItAway(void) {
  TextOSCHover hover = TextOSCHoverTurned(TextOSCHoverAt(true, 0), false, 10);
  assert(near(TextOSCHoverLevel(hover, 10), 1));
  assert(TextOSCHoverLevel(hover, 10 + D / 2) < 0.5);
  assert(near(TextOSCHoverLevel(hover, 10 + D), 0));
}

// Turning around partway starts from where the band had got to, so it never
// jumps, and still finishes one duration after the turn.
static void testTurningAroundIsContinuous(void) {
  TextOSCHover in = TextOSCHoverTurned(TextOSCHoverAt(false, 0), true, 10);
  double reached = TextOSCHoverLevel(in, 10 + D / 4);
  TextOSCHover out = TextOSCHoverTurned(in, false, 10 + D / 4);
  assert(near(TextOSCHoverLevel(out, 10 + D / 4), reached));
  assert(TextOSCHoverLevel(out, 10 + D / 2) < reached);
  assert(near(TextOSCHoverLevel(out, 10 + D / 4 + D), 0));
  // The same state again changes nothing.
  TextOSCHover same = TextOSCHoverTurned(out, false, 10 + D / 2);
  assert(same.changedAt == out.changedAt && same.from == out.from);
}

int main(void) {
  testArrivingGrowsWithAnEaseOut();
  testLeavingShrinksItAway();
  testTurningAroundIsContinuous();
  puts("HoverTests passed");
  return 0;
}
