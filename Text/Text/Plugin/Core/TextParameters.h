/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once

#import <Foundation/Foundation.h>

// FxPlug parameter IDs run from 1 to 9999, and a generator may not use 300 to
// 302 (docs/host/parameters.md). The inspector lists parameters in the order
// they are added, not by ID.
//
// The inspector shows the Template row, the Text row, the Font row, the
// Style row, the Animate row and the Said Word row; everything else is hidden and set by a template, the
// Creator or one of those rows. Text itself is a hidden string holding the text
// with its accent markup (TextMarkup.h), which the Text row edits.
// Numbers stay parameters rather than joining the look, so they keyframe
// through the on-screen control and survive FCPXML export, which drops
// strings (docs/host/parameters.md):
// - Position is the box's anchor point as a fraction of the frame from its
//   bottom-left corner; Size and Width are in frame pixels at full
//   resolution, and a Width of 0 fits the box to the text.
// - Font Name is the face's PostScript name, edited through the Font row.
// - Alignment and Anchor are TextAlignment and TextAnchor numbers.
// - Line Spacing is in frame pixels; Tracking is a percentage of the size.
// - Look holds the rest of the style as JSON (TextLookJSON.h), and Template
//   the number of the template it came from, 0 for none.
// - Said Word is keyframed, by FCPXML or in the inspector, with when each
//   word is said, counting the words: 0 paces the words evenly where nothing
//   is keyframed, and otherwise below 1 is before the first, each word's
//   number from 1 as it starts, one past the last once the marks clear
//   (Core/TextState.m). It is a custom parameter (TextSaidWordValue.h), so the
//   host keyframes it natively beside its own view, the Said Word row.
// - Animate In and Animate Out are whether the look's motion plays as the
//   clip starts and ends, edited through the Animate row's In and Out.
// - Word by Word makes each word come on as it is said, playing the look's
//   entrance word by word; off, the text comes on whole. A template sets it,
//   and the Animate row's Word switch, and it takes the place of the look's
//   own choice (TextLook's lookRevealingWords:).
//
// Retired IDs stay unused so an old project's value is never read as
// something else: 3 was a font menu, which crashes FCPXML import and export
// in FCP 13.0, 9 the Alignment row, now in the Creator, 21 Said Word as a
// whole number and 25 a row of its own, before it was a custom parameter.
enum {
  TextParameterString = 1,
  TextParameterPosition = 2,
  TextParameterSize = 4,
  TextParameterColour = 5,
  TextParameterWidth = 6,
  TextParameterFontName = 7,
  TextParameterFontRow = 8,
  TextParameterAlignment = 10,
  TextParameterAnchor = 11,
  TextParameterLineSpacing = 12,
  TextParameterTracking = 13,
  TextParameterHeader = 14,
  TextParameterLook = 15,
  TextParameterTemplateRow = 16,
  TextParameterTemplate = 17,
  TextParameterAnimateIn = 18,
  TextParameterAnimateOut = 19,
  TextParameterTextRow = 20,
  TextParameterWordByWord = 22,
  TextParameterStyleRow = 23,
  TextParameterAnimateRow = 24,
  TextParameterSaidWord = 26,
  // The Style panel's keyframed controls (Core/TextStyleSlots.h): the claimed
  // slots, a hidden string, and the first of the slots, custom parameters
  // registered hidden and published, through TextParameterStyleSlotFirst +
  // TextStyleSlotCount - 1.
  TextParameterStyleSlots = 27,
  TextParameterStyleSlotFirst = 31,
};

static NSString *const TextDefaultFontName = @"HelveticaNeue";


// Parameter ranges, shared by registration and the on-screen control's drags.
static const double TextSizeMinimum = 1, TextSizeMaximum = 2000;
static const double TextWidthMinimum = 1, TextWidthMaximum = 10000;
static const double TextLineSpacingMinimum = -1000, TextLineSpacingMaximum = 1000;
