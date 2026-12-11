/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "InspectorHost.h"
#import "TextFontRow.h"
#import "TextParameters.h"

#import <assert.h>
#import <stdio.h>

static void Choose(ICPopUpButton *menu, NSString *title) {
  [menu.menu.delegate menuNeedsUpdate:menu.menu];
  [menu selectItemWithTitle:title];
  assert(menu.selectedItem);
  [menu sendAction:menu.action to:menu.target];
}

// The row shows the stored face on refresh, an empty value as the default
// face, and stays disabled until the host can be read.
static void testRefreshShowsTheStoredFace(void) {
  InspectorHost *host = [InspectorHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:clock];
  assert(!row.enabled);
  host.values[@(TextParameterFontName)] = @"Helvetica-Bold";
  [row refreshInspectorValuesInAction:host];
  assert(row.enabled && [row.fontName isEqualToString:@"Helvetica-Bold"]);
  assert([row.styleMenu.titleOfSelectedItem isEqualToString:@"Bold"]);
  host.values[@(TextParameterFontName)] = @"";
  [row refreshInspectorValuesInAction:host];
  assert([row.fontName isEqualToString:TextDefaultFontName]);
}

// A pick writes Font Name once, inside one host action and one undo group
// named for the edit.
static void testPicksWriteOneUndoStep(void) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterFontName)] = @"Helvetica";
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  [row refreshInspectorValuesInAction:host];
  Choose(row.styleMenu, @"Bold");
  assert(host.writes == 1 && [host.values[@(TextParameterFontName)] isEqualToString:@"Helvetica-Bold"]);
  assert(host.depthAtWrite == 1 && host.undoDepthAtWrite == 1 && [host.undoName isEqualToString:@"Change Font"]);
  assert(host.actionDepth == 0 && host.undoDepth == 0);
}

// When the host turns the write down, the row goes back to the stored face
// rather than showing a pick that was never saved.
static void testRefusedWritesShowTheStoredFace(void) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterFontName)] = @"Helvetica";
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:clock];
  // The clock refreshes only views it holds, which the row joins on screen.
  [clock addView:row];
  [row refreshInspectorValuesInAction:host];
  host.refuseWrites = YES;
  Choose(row.styleMenu, @"Bold");
  assert(host.writes == 1 && [row.fontName isEqualToString:@"Helvetica"]);
  [clock removeView:row];
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testRefreshShowsTheStoredFace();
    testPicksWriteOneUndoStep();
    testRefusedWritesShowTheStoredFace();
  }
  puts("FontRowTests passed");
  return 0;
}
