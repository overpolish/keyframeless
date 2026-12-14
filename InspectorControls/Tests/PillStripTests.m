/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The pill strip: one pill lit at a time, shown without reporting, a pick
// reported once and kept lit even when the lit pill is clicked again, pills
// rebuilt only for new titles, the strip scrolling the lit pill into view,
// and the host's keyframe gutter left free.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <math.h>
#import <stdio.h>

#import "ICPillStripRow.h"
#import "InspectorTokens.h"

static NSArray<NSString *> *Words(NSUInteger count) {
  NSMutableArray<NSString *> *words = [NSMutableArray arrayWithObject:@"Auto"];
  for (NSUInteger i = 1; i < count; ++i) [words addObject:[NSString stringWithFormat:@"word%lu", (unsigned long)i]];
  return words;
}

static void testOnePillIsLit(void) {
  ICPillStripRow *row = [[ICPillStripRow alloc] initWithLabel:@"Said Word"];
  __block NSInteger picks = 0, picked = -1;
  row.onPick = ^(NSUInteger index) {
    ++picks;
    picked = (NSInteger)index;
  };
  row.titles = Words(4);
  NSArray<NSButton *> *first = row.pills;
  assert(first.count == 4 && row.selectedIndex == -1 && [first[2].title isEqualToString:@"word2"]);
  row.selectedIndex = 2;
  assert(picks == 0 && first[2].state == NSControlStateValueOn && first[1].state == NSControlStateValueOff);
  assert([first[2].bezelColor isEqual:ICInspectorTokens.accentMatchingHost] && !first[1].bezelColor);
  [first[1] performClick:nil];
  assert(picks == 1 && picked == 1 && row.selectedIndex == 1 && first[2].state == NSControlStateValueOff);
  [first[1] performClick:nil];
  assert(picks == 2 && first[1].state == NSControlStateValueOn);
  row.titles = Words(4);
  assert(row.pills.firstObject == first.firstObject && row.selectedIndex == 1);
  row.titles = Words(2);
  assert(row.pills.count == 2 && row.selectedIndex == 1);
  row.titles = @[ @"Auto" ];
  assert(row.selectedIndex == -1);
  row.selectedIndex = 7;
  assert(row.selectedIndex == -1);
  row.enabled = NO;
  assert(!row.pills[0].enabled && [row.titleLabel.textColor isEqual:ICInspectorTokens.disabledTextColor]);
}

// Sized by constraints as an inspector sizes it, the strip runs from the
// value column to the value edge, leaving the host's keyframe gutter free,
// lighting a pill out of sight scrolls it into view, and pills that fit end
// on the value edge.
static void testTheStripScrollsToTheLitPill(void) {
  NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 400, 100)
                                                 styleMask:NSWindowStyleMaskTitled
                                                   backing:NSBackingStoreBuffered
                                                     defer:NO];
  window.releasedWhenClosed = NO;
  ICPillStripRow *row = [[ICPillStripRow alloc] initWithLabel:@"Said Word"];
  row.translatesAutoresizingMaskIntoConstraints = NO;
  NSView *content = window.contentView;
  [content addSubview:row];
  [NSLayoutConstraint activateConstraints:@[
    [row.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
    [row.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
    [row.topAnchor constraintEqualToAnchor:content.topAnchor]
  ]];
  row.titles = Words(30);
  [window layoutIfNeeded];
  assert(fabs(NSHeight(row.frame) - ICInspectorRowHeight) < 0.5);
  assert(fabs(NSMaxX(row.scrollView.frame) - ICInspectorValueEdge(400)) < 0.5);
  for (NSView *view in row.subviews) assert(NSMaxX(view.frame) <= ICInspectorValueEdge(400) + 0.5);
  NSClipView *clip = row.scrollView.contentView;
  assert(NSMinX(clip.bounds) == 0 && row.scrollView.edgeFades.start == 0 && row.scrollView.edgeFades.end > 0);
  row.selectedIndex = 29;
  NSRect lit = [row.pills[29] convertRect:row.pills[29].bounds toView:row.scrollView];
  assert(NSMinX(clip.bounds) > 0 && NSMaxX(lit) <= NSWidth(row.scrollView.frame) + 0.5);
  assert(row.scrollView.edgeFades.start > 0);
  // A few pills that fit end on the value edge, the strip as wide as they are.
  row.titles = Words(2);
  [window layoutIfNeeded];
  NSRect last = [row.pills[1] convertRect:row.pills[1].bounds toView:row];
  assert(fabs(NSMaxX(last) - ICInspectorValueEdge(400)) < 0.5 && NSMinX(row.scrollView.frame) > ICInspectorLabelColumnWidth(400, 120));
  assert(row.scrollView.edgeFades.start == 0 && row.scrollView.edgeFades.end == 0);
  [window close];
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testOnePillIsLit();
    testTheStripScrollsToTheLitPill();
  }
  puts("PillStripTests: one lit pill, quiet showing, picks, rebuilding, scrolling to the lit pill, a free keyframe gutter and pills ending on the value edge passed");
  return 0;
}
