/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Helpers the layout, raster and drag suites share.
#pragma once
#import "TextLayout.h"

#import <assert.h>
#import <stdio.h>
#import <stdlib.h>
#import <string.h>

// A frame that does not start at the origin, so tile offsets are exercised.
static const CGRect Frame = {{-960, -540}, {1920, 1080}};
static const CGPoint Centre = {0.5, 0.5};

static inline TextStyle *MakeStyle(NSString *font, CGFloat size) {
  return [[TextStyle alloc] initWithFontName:font size:size colour:(TextColour){1, 1, 1, 1}];
}

static inline TextPlacement At(CGPoint position) {
  return TextPlacementMake(position, 0);
}

static inline TextPlacement Aligned(CGPoint position, CGFloat width, TextAlignment alignment, TextAnchor anchor) {
  return (TextPlacement){position, width, alignment, anchor};
}

static inline TextLayout *Layout(NSString *text, TextStyle *style, TextPlacement placement) {
  return [TextLayout layoutWithText:text style:style frame:Frame.size placement:placement];
}

static inline BOOL Near(CGFloat a, CGFloat b, CGFloat tolerance) {
  return fabs(a - b) <= tolerance;
}

// The rows and columns a coverage mask has ink in. Rows count up from the
// buffer's first row, which is the bottom of the tile.
typedef struct {
  size_t left, right, lowRow, highRow;
  BOOL empty;
} Ink;

static inline Ink InkBounds(const uint8_t *pixels, size_t width, size_t height) {
  Ink ink = {width, 0, height, 0, YES};
  for (size_t y = 0; y < height; y++)
    for (size_t x = 0; x < width; x++) {
      if (!pixels[y * width + x]) continue;
      ink.empty = NO;
      if (x < ink.left) ink.left = x;
      if (x > ink.right) ink.right = x;
      if (y < ink.lowRow) ink.lowRow = y;
      if (y > ink.highRow) ink.highRow = y;
    }
  return ink;
}
