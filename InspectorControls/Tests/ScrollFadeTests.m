/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// A scroll area's content fades at an end with more beyond it: up to the fade
// length, growing with the first stretch scrolled from that end, and not at
// all when everything fits.
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
#import <assert.h>
#import <stdio.h>

#import "ICFadingScrollView.h"

@interface FlippedView : NSView
@end
@implementation FlippedView
- (BOOL)isFlipped {
  return YES;
}
@end

static BOOL Same(ICEdgeFades fades, CGFloat start, CGFloat end) {
  return fades.start == start && fades.end == end;
}

// The rule alone: positions past either end clamp, and the fade arrives
// with the first points scrolled.
static void testFadeLengths(void) {
  assert(Same(ICEdgeFadesAt(0, 0, 16), 0, 0));
  assert(Same(ICEdgeFadesAt(0, 100, 16), 0, 16));
  assert(Same(ICEdgeFadesAt(5, 100, 16), 5, 16));
  assert(Same(ICEdgeFadesAt(50, 100, 16), 16, 16));
  assert(Same(ICEdgeFadesAt(95, 100, 16), 16, 5));
  assert(Same(ICEdgeFadesAt(100, 100, 16), 16, 0));
  assert(Same(ICEdgeFadesAt(-20, 100, 16), 0, 16) && Same(ICEdgeFadesAt(300, 100, 16), 16, 0));
}

static void ScrollTo(ICFadingScrollView *scroll, CGFloat y) {
  [scroll.contentView scrollToPoint:NSMakePoint(0, y)];
  [scroll reflectScrolledClipView:scroll.contentView];
}

// A scroll view masks its clip view only while there is more to scroll,
// fading the end that has more, keeps the mask over what the clip view shows
// as it scrolls, and drops it once everything fits.
static void testScrollViewMasksTheEndsWithMore(void) {
  ICFadingScrollView *scroll = [[ICFadingScrollView alloc] initWithFrame:NSMakeRect(0, 0, 200, 100)];
  FlippedView *content = [[FlippedView alloc] initWithFrame:NSMakeRect(0, 0, 200, 300)];
  scroll.documentView = content;
  ScrollTo(scroll, 0);
  assert(Same(scroll.edgeFades, 0, 16));
  CAGradientLayer *mask = (CAGradientLayer *)scroll.contentView.layer.mask;
  assert([mask isKindOfClass:CAGradientLayer.class] && [mask.locations[1] doubleValue] == 0);
  assert(fabs([mask.locations[2] doubleValue] - 0.84) < 1e-9);
  ScrollTo(scroll, 100);
  assert(Same(scroll.edgeFades, 16, 16));
  // The clip view's layer moves its bounds as it scrolls; the mask moves too.
  assert(CGRectEqualToRect(mask.frame, scroll.contentView.layer.bounds));
  ScrollTo(scroll, 200);
  assert(Same(scroll.edgeFades, 16, 0) && [mask.locations[2] doubleValue] == 1);
  content.frameSize = NSMakeSize(200, 80);
  ScrollTo(scroll, 0);
  assert(Same(scroll.edgeFades, 0, 0) && !scroll.contentView.layer.mask);
}

int main(void) {
  @autoreleasepool {
    testFadeLengths();
    testScrollViewMasksTheEndsWithMore();
  }
  puts("ScrollFadeTests: fade lengths, masks at each end and none when content fits passed");
  return 0;
}
