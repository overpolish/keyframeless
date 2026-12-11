/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "InspectorHost.h"
#import "TextAlignmentRow.h"
#import "TextLayout.h"
#import "TextParameters.h"

#import <assert.h>
#import <stdio.h>

static InspectorHost *HostWith(int alignment, int anchor) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterAlignment)] = @(alignment);
  host.values[@(TextParameterAnchor)] = @(anchor);
  return host;
}

static void Pick(TextAlignmentRow *row, NSUInteger group, NSInteger index) {
  NSSegmentedControl *control = row.groups[group];
  control.selectedSegment = index;
  [control sendAction:control.action to:control.target];
}

// The row shows the stored alignment and anchor, stays off until the host can
// be read, and its option order is the parameters' values.
static void testRefreshShowsTheStoredChoices(void) {
  InspectorHost *host = HostWith(TextAlignmentRight, TextAnchorBottom);
  TextAlignmentRow *row = [[TextAlignmentRow alloc] initWithAPIManager:host
                                                                 clock:[[KFInspectorClock alloc] initWithManager:host]];
  assert(!row.enabled);
  [row refreshInspectorValuesInAction:host];
  assert(row.enabled && [row selectedIndexInGroup:0] == TextAlignmentRight && [row selectedIndexInGroup:1] == TextAnchorBottom);
  [host.values removeObjectForKey:@(TextParameterAnchor)];
  [row refreshInspectorValuesInAction:host];
  assert(!row.enabled);
}

// A pick writes its own parameter once, inside one host action and one undo
// group named for the edit, and leaves the other alone.
static void testPicksWriteOneUndoStep(void) {
  InspectorHost *host = HostWith(TextAlignmentCentre, TextAnchorMiddle);
  TextAlignmentRow *row = [[TextAlignmentRow alloc] initWithAPIManager:host
                                                                 clock:[[KFInspectorClock alloc] initWithManager:host]];
  [row refreshInspectorValuesInAction:host];
  Pick(row, 1, TextAnchorBottom);
  assert(host.writes == 1 && [host.values[@(TextParameterAnchor)] isEqual:@(TextAnchorBottom)]);
  assert([host.values[@(TextParameterAlignment)] isEqual:@(TextAlignmentCentre)]);
  assert(host.depthAtWrite == 1 && host.undoDepthAtWrite == 1 && [host.undoName isEqualToString:@"Change Alignment"]);
  assert(host.actionDepth == 0 && host.undoDepth == 0);
}

// When the host turns a write down, the row goes back to the stored choice.
static void testRefusedWritesShowTheStoredChoice(void) {
  InspectorHost *host = HostWith(TextAlignmentLeft, TextAnchorTop);
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextAlignmentRow *row = [[TextAlignmentRow alloc] initWithAPIManager:host clock:clock];
  [clock addView:row];
  [row refreshInspectorValuesInAction:host];
  host.refuseWrites = YES;
  Pick(row, 0, TextAlignmentRight);
  assert(host.writes == 1 && [row selectedIndexInGroup:0] == TextAlignmentLeft);
  [clock removeView:row];
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testRefreshShowsTheStoredChoices();
    testPicksWriteOneUndoStep();
    testRefusedWritesShowTheStoredChoice();
  }
  puts("AlignmentRowTests passed");
  return 0;
}
