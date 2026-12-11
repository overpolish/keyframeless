/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once

// FxPlug parameter IDs run from 1 to 9999, and a generator may not use 300 to
// 302 (docs/host/parameters.md). The inspector lists parameters in the order
// they are added, not by ID. Position is the text's centre as a fraction of
// the frame from its bottom-left corner. Size and Width are in frame pixels at
// full resolution; a Width of 0 fits the box to the text.
enum {
  TextParameterString = 1,
  TextParameterPosition = 2,
  TextParameterFont = 3,
  TextParameterSize = 4,
  TextParameterColour = 5,
  TextParameterWidth = 6,
};

// Parameter ranges, shared by registration and the on-screen control's drags.
static const double TextSizeMinimum = 1, TextSizeMaximum = 2000;
static const double TextWidthMinimum = 1, TextWidthMaximum = 10000;
