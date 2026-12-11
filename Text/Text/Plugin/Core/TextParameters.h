/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once

#import <Foundation/Foundation.h>

// FxPlug parameter IDs run from 1 to 9999, and a generator may not use 300 to
// 302 (docs/host/parameters.md). The inspector lists parameters in the order
// they are added, not by ID. Position is the text's centre as a fraction of
// the frame from its bottom-left corner. Size and Width are in frame pixels at
// full resolution; a Width of 0 fits the box to the text.
//
// Font Name is the face's PostScript name in a hidden string, edited through
// the Font Row's custom view. Alignment and Anchor are hidden numbers
// (TextAlignment and TextAnchor) edited through the Alignment Row. Line
// Spacing is in frame pixels; Tracking is a percentage of the type size. ID 3 belonged to a font menu, which crashes
// FCPXML import and export in FCP 13.0, and stays unused so an old project's
// value is never read as something else.
enum {
  TextParameterString = 1,
  TextParameterPosition = 2,
  TextParameterSize = 4,
  TextParameterColour = 5,
  TextParameterWidth = 6,
  TextParameterFontName = 7,
  TextParameterFontRow = 8,
  TextParameterAlignmentRow = 9,
  TextParameterAlignment = 10,
  TextParameterAnchor = 11,
  TextParameterLineSpacing = 12,
  TextParameterTracking = 13,
  TextParameterHeader = 14,
};

static NSString *const TextDefaultFontName = @"HelveticaNeue";

// Parameter ranges, shared by registration and the on-screen control's drags.
static const double TextSizeMinimum = 1, TextSizeMaximum = 2000;
static const double TextWidthMinimum = 1, TextWidthMaximum = 10000;
static const double TextLineSpacingMinimum = -1000, TextLineSpacingMaximum = 1000;
