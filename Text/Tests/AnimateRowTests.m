/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "InspectorHost.h"
#import "TextAnimateRow.h"
#import "TextParameters.h"

#import <assert.h>
#import <stdio.h>

// A refresh shows each stored switch; clicking one writes its own parameter
// once, inside one host action and one undo group named for it, and the
// switch keeps its new state through the refresh that follows.
static void testSwitchesWriteTheirParameters(void) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterAnimateIn)] = @YES;
  host.values[@(TextParameterAnimateOut)] = @YES;
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextAnimateRow *row = [[TextAnimateRow alloc] initWithAPIManager:host clock:clock];
  [clock addView:row];
  [row refreshInspectorValuesInAction:host];
  assert([row isOnAtIndex:0] && [row isOnAtIndex:1]);
  [row.buttons[1] performClick:nil];
  assert(host.writes == 1 && [host.values[@(TextParameterAnimateOut)] isEqual:@NO]);
  assert([host.values[@(TextParameterAnimateIn)] isEqual:@YES]);
  assert(host.depthAtWrite == 1 && host.undoDepthAtWrite == 1 && [host.undoName isEqualToString:@"Animate Out"]);
  [row refreshInspectorValuesInAction:host];
  assert([row isOnAtIndex:0] && ![row isOnAtIndex:1]);
  host.values[@(TextParameterAnimateIn)] = @NO;
  [row refreshInspectorValuesInAction:host];
  assert(![row isOnAtIndex:0]);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testSwitchesWriteTheirParameters();
  }
  puts("AnimateRowTests: refresh shows the switches, a click writes its parameter in one undo step passed");
  return 0;
}
