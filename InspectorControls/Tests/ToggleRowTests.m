/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The toggle row: independent switches, shown without reporting, a flip
// reported for the one switch flipped, the host's accent, and the switches
// ending on the value edge, as the panel row's button does, when constraints
// size the row.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <math.h>
#import <stdio.h>

#import "ICPanelRow.h"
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
  assert(row.buttons.count == 2 && [row.buttons[1].title isEqualToString:@"Out"]);
  assert([row.buttons[0].bezelColor isEqual:ICInspectorTokens.accentMatchingHost]);
  [row.buttons[1] performClick:nil];
  assert(flips == 1 && lastIndex == 1 && lastOn == 0 && [row isOnAtIndex:0] && ![row isOnAtIndex:1]);
  // Lit in the host's accent only while on, after a click or the host's word.
  assert(!row.buttons[1].bezelColor && [row.buttons[0].bezelColor isEqual:ICInspectorTokens.accentMatchingHost]);
  [row.buttons[1] performClick:nil];
  assert(flips == 2 && lastIndex == 1 && lastOn == 1);
  assert([row.buttons[1].bezelColor isEqual:ICInspectorTokens.accentMatchingHost]);
  [row setOn:NO atIndex:0];
  assert(flips == 2 && ![row isOnAtIndex:0] && ![row isOnAtIndex:2] && !row.buttons[0].bezelColor);
  row.enabled = NO;
  assert(!row.buttons[0].enabled && [row.titleLabel.textColor isEqual:ICInspectorTokens.disabledTextColor]);
}

// Sized by constraints, as an inspector sizes it, the row is one row high,
// its label at the inspector's inset and its last switch ending on the value
// edge where the panel row's button ends, the two switches apart.
static void testSwitchesEndOnTheValueEdge(void) {
  NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 400, 100)
                                                 styleMask:NSWindowStyleMaskTitled
                                                   backing:NSBackingStoreBuffered
                                                     defer:NO];
  window.releasedWhenClosed = NO;
  ICToggleRow *row = AnimateRow();
  ICPanelRow *style = [[ICPanelRow alloc] initWithLabel:@"Style" symbolName:@"paintpalette" panelSize:NSMakeSize(320, 420)];
  NSView *content = window.contentView;
  NSMutableArray *constraints = [NSMutableArray array];
  for (NSView *each in @[ row, style ]) {
    each.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:each];
    [constraints addObject:[each.leadingAnchor constraintEqualToAnchor:content.leadingAnchor]];
    [constraints addObject:[each.trailingAnchor constraintEqualToAnchor:content.trailingAnchor]];
  }
  [constraints addObject:[row.topAnchor constraintEqualToAnchor:content.topAnchor]];
  [constraints addObject:[style.topAnchor constraintEqualToAnchor:row.bottomAnchor]];
  [NSLayoutConstraint activateConstraints:constraints];
  [window layoutIfNeeded];
  assert(fabs(NSHeight(row.frame) - ICInspectorRowHeight) < 0.5);
  assert(fabs(NSMinX(row.titleLabel.frame) - ICInspectorLabelInset) < 0.5);
  assert(fabs(NSMaxX(row.buttons[1].frame) - ICInspectorValueEdge(400)) < 0.5);
  assert(fabs(NSMaxX(row.buttons[1].frame) - NSMaxX(style.button.frame)) < 0.5);
  assert(NSMinX(row.buttons[1].frame) > NSMaxX(row.buttons[0].frame));
  [window close];
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testSwitchesFlipOneAtATime();
    testSwitchesEndOnTheValueEdge();
  }
  puts("ToggleRowTests: independent switches, quiet showing, one flip reported, accent and value edge with the panel row passed");
  return 0;
}
