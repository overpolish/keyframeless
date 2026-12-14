/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The toggle row: independent switches, shown without reporting, a flip
// reported for the one switch flipped, the host's accent, and the switches
// ending on the value edge when constraints size the row.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <math.h>
#import <stdio.h>

#import "ICToggleRow.h"
#import "InspectorTokens.h"

static ICToggleRow *AnimateRow(void) {
  return [[ICToggleRow alloc] initWithLabel:@"Animate" titles:@[ @"In", @"Out" ]];
}

// Each switch is on or off by itself; showing a state reports nothing, and
// clicking reports only the switch it flipped, with its new state.
static void testSwitchesFlipOneAtATime(void) {
  ICToggleRow *row = AnimateRow();
  __block NSInteger flips = 0, lastIndex = -1, lastOn = -1;
  row.onToggle = ^(NSUInteger index, BOOL on) {
    ++flips;
    lastIndex = (NSInteger)index;
    lastOn = on;
  };
  [row setOn:YES atIndex:0];
  [row setOn:YES atIndex:1];
  assert([row isOnAtIndex:0] && [row isOnAtIndex:1] && flips == 0);
  assert([[row.control labelForSegment:1] isEqualToString:@"Out"]);
  assert([row.control.selectedSegmentBezelColor isEqual:ICInspectorTokens.selectedSegmentBezelColor]);
  [row.control setSelected:NO forSegment:1];
  [row.control sendAction:row.control.action to:row.control.target];
  assert(flips == 1 && lastIndex == 1 && lastOn == 0 && [row isOnAtIndex:0] && ![row isOnAtIndex:1]);
  [row.control setSelected:YES forSegment:1];
  [row.control sendAction:row.control.action to:row.control.target];
  assert(flips == 2 && lastIndex == 1 && lastOn == 1);
  [row setOn:NO atIndex:0];
  [row.control sendAction:row.control.action to:row.control.target];
  assert(flips == 2 && ![row isOnAtIndex:0] && ![row isOnAtIndex:2]);
  row.enabled = NO;
  assert(!row.control.enabled && [row.titleLabel.textColor isEqual:ICInspectorTokens.disabledTextColor]);
}

// Sized by constraints, as an inspector sizes it, the row is one row high,
// its label at the inspector's inset and its switches ending on the value
// edge.
static void testSwitchesEndOnTheValueEdge(void) {
  NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 400, 100)
                                                 styleMask:NSWindowStyleMaskTitled
                                                   backing:NSBackingStoreBuffered
                                                     defer:NO];
  window.releasedWhenClosed = NO;
  ICToggleRow *row = AnimateRow();
  row.translatesAutoresizingMaskIntoConstraints = NO;
  NSView *content = window.contentView;
  [content addSubview:row];
  [NSLayoutConstraint activateConstraints:@[
    [row.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
    [row.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
    [row.topAnchor constraintEqualToAnchor:content.topAnchor]
  ]];
  [window layoutIfNeeded];
  assert(fabs(NSHeight(row.frame) - ICInspectorRowHeight) < 0.5);
  assert(fabs(NSMinX(row.titleLabel.frame) - ICInspectorLabelInset) < 0.5);
  assert(fabs(NSMaxX(row.control.frame) - ICInspectorValueEdge(400)) < 0.5 && NSWidth(row.control.frame) > 80);
  [window close];
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testSwitchesFlipOneAtATime();
    testSwitchesEndOnTheValueEdge();
  }
  puts("ToggleRowTests: independent switches, quiet showing, one flip reported, accent and value edge passed");
  return 0;
}
