/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "OSCHandle.h"
#import "TextLayout.h"

// What a drag of the text's box changes, as the parameters hold it: Size,
// Line Spacing, and Placement (Position and Width; the alignment and anchor
// stay as they are).
typedef struct {
  CGFloat size;
  CGFloat lineSpacing;
  TextPlacement placement;
} TextGeometry;

// The geometry a drag leads to. `start` is the geometry when the pointer went
// down and `box` the text's box then, in frame space, with the handles on it
// grown by `padding` frame pixels, as a background around the text is;
// `delta` is how far the pointer has moved since, in frame pixels. Position
// follows the new text box's anchor point, whatever the alignment and anchor.
//
// - The body moves the text.
// - A corner scales Size, Line Spacing, and Width when it is set, keeping the
//   padded box's opposite corner where it was and its dragged corner under
//   the pointer; padding is in ems, so it scales with the text.
// - A left or right side sets Width, keeping the opposite side where it was.
//   An unset Width starts from the box's width.
//
// `fromCentre` keeps the box's centre where it was instead. Results stay
// within the parameters' ranges.
TextGeometry TextDragGeometry(TextGeometry start, CGRect box, CGFloat padding, OSCHandle handle, CGPoint delta,
                              CGSize frame, BOOL fromCentre);
