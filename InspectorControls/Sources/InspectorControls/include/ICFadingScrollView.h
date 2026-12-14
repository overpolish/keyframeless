/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// How far a scroll area's content fades at each end, in points.
typedef struct {
  CGFloat start, end;
} ICEdgeFades;

// The longest fade at an end with more beyond it.
static const CGFloat ICScrollFadeLength = 16;

// How far the content fades at each end when scrolled to `position` of
// `maximum`: up to `length` at an end with more beyond it, growing with the
// first `length` points scrolled from that end so the fade arrives with the
// scroll rather than all at once. Nothing fades when everything fits.
ICEdgeFades ICEdgeFadesAt(CGFloat position, CGFloat maximum, CGFloat length);

// A scroll view whose content fades out at an end with more to scroll, as
// Screenwide's scroll areas do. The fade is a mask on the clip view, not a
// band painted over the content, so it reads the same on any background, and
// the overlay scroller sits outside it. It scrolls down unless made
// horizontal; give a vertical one a flipped document view so content starts
// at the top.
@interface ICFadingScrollView : NSScrollView
// Scrolls and fades sideways, with no scroller, as a strip of choices does.
@property(nonatomic, getter=isHorizontal) BOOL horizontal;
// The fades for the current scroll position, from the top or the left.
@property(nonatomic, readonly) ICEdgeFades edgeFades;
@end

NS_ASSUME_NONNULL_END
