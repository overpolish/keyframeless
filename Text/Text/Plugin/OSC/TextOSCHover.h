/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#include <math.h>
#include <stdbool.h>

// How far the hover band is shown, 0 to 1, moving towards 1 while the pointer
// rests on the box and back to 0 once it leaves, each way with an ease-out
// over TextOSCHoverDuration seconds. The level is read from the clock rather
// than counted frame by frame: the host draws the control only on pointer
// events (docs/host/on-screen-controls.md), so it lands right whichever events
// arrive. Turning around partway starts from the level reached, so the band
// never jumps.
static const double TextOSCHoverDuration = 0.16;

typedef struct {
  double from;      // The level when the pointer last arrived or left.
  double changedAt; // When that was, in seconds of system uptime.
  bool on;          // Whether the pointer is on the box.
} TextOSCHover;

static inline double TextOSCHoverLevel(TextOSCHover hover, double now) {
  double t = fmin(fmax((now - hover.changedAt) / TextOSCHoverDuration, 0), 1);
  double eased = 1 - pow(1 - t, 3);
  return hover.from + ((hover.on ? 1 : 0) - hover.from) * eased;
}

static inline TextOSCHover TextOSCHoverTurned(TextOSCHover hover, bool on, double now) {
  if (hover.on == on) return hover;
  return (TextOSCHover){TextOSCHoverLevel(hover, now), now, on};
}

// The band settled fully on or off, with nothing left to animate.
static inline TextOSCHover TextOSCHoverAt(bool on, double now) {
  return (TextOSCHover){on ? 1.0 : 0.0, now - TextOSCHoverDuration, on};
}

static inline bool TextOSCHoverSettled(TextOSCHover hover, double now) {
  return now - hover.changedAt >= TextOSCHoverDuration;
}
