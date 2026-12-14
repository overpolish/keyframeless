/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#pragma once
#import <AppKit/AppKit.h>

// Shared AppKit-only inspector presentation tokens.
// Geometry uses AppKit points; numeric readout offsets are separate from labels.
static const CGFloat ICInspectorRowHeight = 24;
static const CGFloat ICInspectorLabelInset = 21;
static const CGFloat ICInspectorHostGutter = 75;
static const CGFloat ICInspectorTextHeight = 18;
static const CGFloat ICInspectorLabelY = 3;
static const CGFloat ICInspectorValueDrop = 1;
static const CGFloat ICInspectorGroupSpacing = 14; // Suffix edge to next axis.
static const CGFloat ICInspectorLinkSize = 15;
// Every component reserves the same suffix slot, including degrees and empty
// suffixes. Keep scalar/vector rows on the same trailing content guides.
static const CGFloat ICInspectorSuffixWidth = 16;
static const CGFloat ICInspectorSuffixTrailingInset = 1;
static const CGFloat ICInspectorValueSuffixGap = 1;
static const CGFloat ICInspectorFieldTextInset = 2; // Borderless NSTextFieldCell.
static const CGFloat ICInspectorSliderValueSlotWidth = 70;
static const CGFloat ICInspectorSliderValueGap = 8;
// Space from a row's trailing controls to the inspector's edge.
static const CGFloat ICInspectorTrailingInset = 8;
// Cards in a grid (ICCardGrid): their narrowest width, picture height and
// title line, the gap between them, their corner radius, and the ring that
// marks the selected one, drawn inside the card's edge.
static const CGFloat ICInspectorCardMinimumWidth = 96;
static const CGFloat ICInspectorCardImageHeight = 54;
static const CGFloat ICInspectorCardTitleHeight = 16;
static const CGFloat ICInspectorCardGap = 6;
static const CGFloat ICInspectorCardCornerRadius = 5;
static const CGFloat ICInspectorCardRingWidth = 2;

typedef struct {
  NSRect value;
  NSRect suffix;
} ICInspectorValueLayout;

static inline ICInspectorValueLayout ICInspectorLayoutValue(CGFloat leading, CGFloat trailing) {
  CGFloat suffixEnd=MAX(leading,trailing-ICInspectorSuffixTrailingInset);
  CGFloat suffixStart=MAX(leading,suffixEnd-ICInspectorSuffixWidth);
  CGFloat valueEnd=MAX(leading,suffixStart-ICInspectorValueSuffixGap);
  return (ICInspectorValueLayout){
    NSMakeRect(leading,ICInspectorLabelY-ICInspectorValueDrop,valueEnd-leading,ICInspectorTextHeight),
    NSMakeRect(suffixStart,ICInspectorLabelY,suffixEnd-suffixStart,ICInspectorTextHeight)};
}

// Where the inspector's values end at a row's `width`: the host's numeric text
// ends here, short of its keyframe gutter by the suffix column, its gap and the
// field's text inset. A row's last visible mark, a button's edge or a pop-up's
// chevron, ends on it too.
// How far before a row's trailing edge the host centres its keyframe button.
static const CGFloat ICInspectorKeyframeCentreInset = 26;

static inline CGFloat ICInspectorValueEdge(CGFloat width) {
  return width - ICInspectorHostGutter - ICInspectorSuffixWidth - ICInspectorValueSuffixGap - ICInspectorFieldTextInset;
}

static inline CGFloat ICInspectorLabelColumnWidth(CGFloat width, CGFloat minimumContent) {
  CGFloat proposed=round((width<475 ? width*0.3670886076-11.860759 : width*0.3176696611+10.848616)*2)/2;
  return MIN(proposed,MAX(0,width-ICInspectorHostGutter-minimumContent));
}


// Shared gutter placement for property-link badges and section icons.
static inline NSRect ICInspectorGutterIconFrame(NSTextField *label) {
  CGFloat baseline=NSMaxY(label.frame)-label.firstBaselineOffsetFromTop;
  CGFloat center=baseline+label.font.capHeight/2;
  return NSMakeRect((ICInspectorLabelInset-ICInspectorLinkSize)/2+2,
      round((center-ICInspectorLinkSize/2)*2)/2,ICInspectorLinkSize,ICInspectorLinkSize);
}

@interface ICInspectorTokens : NSObject
// A row's label, 12 pt as Final Cut Pro's own inspector labels are.
@property(class, nonatomic, readonly) NSFont *labelFont;
@property(class, nonatomic, readonly) NSFont *selectedLabelFont;
// Smaller text under a choice, as a card's name or an empty grid's note.
@property(class, nonatomic, readonly) NSFont *captionFont;
@property(class, nonatomic, readonly) NSFont *decorationFont;
@property(class, nonatomic, readonly) NSFont *valueFont;
@property(class, nonatomic, readonly) NSColor *labelColor;
@property(class, nonatomic, readonly) NSColor *decorationColor;
@property(class, nonatomic, readonly) NSColor *valueColor;
@property(class, nonatomic, readonly) NSColor *disabledTextColor;
@property(class, nonatomic, readonly) NSColor *accentMatchingHost;
// The bezel colour a selected NSSegmentedControl segment needs to show
// accentMatchingHost, since AppKit lightens the bezel as it draws it.
@property(class, nonatomic, readonly) NSColor *selectedSegmentBezelColor;
// The product's amber. Marks the keypose being edited, and the same value is
// baked into the application icon and the header logo artwork, which no code
// path can read back: change those by hand when this changes.
@property(class, nonatomic, readonly) NSColor *brandAmber;
@property(class, nonatomic, readonly) NSColor *inactiveControlColor;
@property(class, nonatomic, readonly) NSColor *selectionColor;
// A card's face behind its picture.
@property(class, nonatomic, readonly) NSColor *cardFillColor;
@property(class, nonatomic, readonly) NSArray<NSColor *> *curveColors;
@property(class, nonatomic, readonly) NSArray<NSColor *> *linkGroupColors;
@property(class, nonatomic, readonly) NSColor *sliderTrackColor;
@property(class, nonatomic, readonly) NSColor *sliderKnobColor;
@property(class, nonatomic, readonly) NSColor *sliderKnobOutlineColor;
@end
