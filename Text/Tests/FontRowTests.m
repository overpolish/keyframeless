/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TextFontRow.h"
#import "TextParameters.h"

#import <assert.h>
#import <stdio.h>

// A host holding Font Name, with the action and undo APIs a custom view uses.
// It answers the parameter APIs with the two string methods the row calls,
// without claiming the rest of those protocols. `refuseWrites` makes it turn
// down parameter writes, as a host may.
@interface FontHost : NSObject <PROAPIAccessing, FxCustomParameterActionAPI_v4, FxUndoAPI>
@property(nonatomic, copy) NSString *fontName;
@property(nonatomic) BOOL refuseWrites;
@property(nonatomic) NSInteger actionDepth, undoDepth, writes, depthAtWrite, undoDepthAtWrite;
@property(nonatomic, copy) NSString *undoName;
@end

@implementation FontHost
- (id)apiForProtocol:(Protocol *)protocol {
  return self;
}
- (void)startAction:(id)sender {
  self.actionDepth++;
}
- (void)endAction:(id)sender {
  self.actionDepth--;
}
- (CMTime)currentTime {
  return CMTimeMake(1, 1);
}
- (BOOL)startUndoGroup:(NSString *)name {
  self.undoDepth++;
  self.undoName = name;
  return YES;
}
- (BOOL)endUndoGroup {
  self.undoDepth--;
  return YES;
}
- (BOOL)getStringParameterValue:(NSString **)string fromParameter:(UInt32)parameterID {
  if (parameterID != TextParameterFontName) return NO;
  *string = self.fontName;
  return YES;
}
- (BOOL)setStringParameterValue:(NSString *)string toParameter:(UInt32)parameterID {
  self.writes++;
  self.depthAtWrite = self.actionDepth;
  self.undoDepthAtWrite = self.undoDepth;
  if (self.refuseWrites || parameterID != TextParameterFontName) return NO;
  self.fontName = string;
  return YES;
}
@end

static void Choose(ICPopUpButton *menu, NSString *title) {
  [menu.menu.delegate menuNeedsUpdate:menu.menu];
  [menu selectItemWithTitle:title];
  assert(menu.selectedItem);
  [menu sendAction:menu.action to:menu.target];
}

// The row shows the stored face on refresh, an empty value as the default
// face, and stays disabled until the host can be read.
static void testRefreshShowsTheStoredFace(void) {
  FontHost *host = [FontHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:clock];
  assert(!row.enabled);
  host.fontName = @"Helvetica-Bold";
  [row refreshInspectorValuesInAction:host];
  assert(row.enabled && [row.fontName isEqualToString:@"Helvetica-Bold"]);
  assert([row.styleMenu.titleOfSelectedItem isEqualToString:@"Bold"]);
  host.fontName = @"";
  [row refreshInspectorValuesInAction:host];
  assert([row.fontName isEqualToString:TextDefaultFontName]);
}

// A pick writes Font Name once, inside one host action and one undo group
// named for the edit.
static void testPicksWriteOneUndoStep(void) {
  FontHost *host = [FontHost new];
  host.fontName = @"Helvetica";
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  [row refreshInspectorValuesInAction:host];
  Choose(row.styleMenu, @"Bold");
  assert(host.writes == 1 && [host.fontName isEqualToString:@"Helvetica-Bold"]);
  assert(host.depthAtWrite == 1 && host.undoDepthAtWrite == 1 && [host.undoName isEqualToString:@"Change Font"]);
  assert(host.actionDepth == 0 && host.undoDepth == 0);
}

// When the host turns the write down, the row goes back to the stored face
// rather than showing a pick that was never saved.
static void testRefusedWritesShowTheStoredFace(void) {
  FontHost *host = [FontHost new];
  host.fontName = @"Helvetica";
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
