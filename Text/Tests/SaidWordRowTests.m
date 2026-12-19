/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "InspectorHost.h"
#import "TextParameters.h"
#import "TextSaidWordRow.h"

#import <assert.h>
#import <stdio.h>

static TextSaidWordRow *Row(InspectorHost *host) {
  host.values[@(TextParameterString)] = @"Hello, *big* world!";
  host.values[@(TextParameterLook)] = @"{}";
  host.values[@(TextParameterWordByWord)] = @YES;
  host.values[@(TextParameterSaidWord)] = @0;
  return [[TextSaidWordRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
}

static void At(InspectorHost *host, TextSaidWordRow *row, double seconds) {
  host.time = CMTimeMakeWithSeconds(seconds, 600);
  [row refreshInspectorValuesInAction:host];
}

// A click, then the refresh the inspector clock runs after it.
static void Click(InspectorHost *host, TextSaidWordRow *row, NSButton *button) {
  [button performClick:nil];
  [row refreshInspectorValuesInAction:host];
}

// The pills are Auto and the text's words, punctuation and markup left out;
// Auto lights at 0 and each word at its number; none lights past the last.
static void testPillsShowTheSaidWord(void) {
  InspectorHost *host = [InspectorHost new];
  TextSaidWordRow *row = Row(host);
  At(host, row, 1);
  NSArray *titles = @[ @"Auto", @"Hello", @"big", @"world" ];
  assert([row.titles isEqualToArray:titles] && row.selectedIndex == 0);
  // Video Animation lists keyframed parameters by name, and Said Word
  // registers without one, so the row names it as it refreshes.
  assert([host.names[@(TextParameterSaidWord)] isEqualToString:@"Said Word"]);
  host.values[@(TextParameterSaidWord)] = @2;
  At(host, row, 1);
  assert(row.selectedIndex == 2);
  host.values[@(TextParameterSaidWord)] = @4;
  At(host, row, 1);
  assert(row.selectedIndex == -1);
}

// A pick sets Said Word at the playhead, once, in one host action and one
// undo group named for it; the host keeps the whole clip's word until it is
// keyframed, as it does for any parameter.
static void testPicksSetTheWordAtThePlayhead(void) {
  InspectorHost *host = [InspectorHost new];
  TextSaidWordRow *row = Row(host);
  At(host, row, 1);
  Click(host, row, row.pills[3]);
  assert([host.values[@(TextParameterSaidWord)] isEqual:@3] && host.writes == 1 && row.selectedIndex == 3);
  assert(host.depthAtWrite == 1 && host.undoDepthAtWrite == 1 && [host.undoName isEqualToString:@"Said Word"]);
}

// Once the host keyframes Said Word, a pick at the playhead keyframes the
// word there, and the lit pill follows the playhead from keyframe to keyframe.
static void testKeyframedPicksFollowThePlayhead(void) {
  InspectorHost *host = [InspectorHost new];
  TextSaidWordRow *row = Row(host);
  host.keyframes[@(TextParameterSaidWord)] = [@[ [@[ @0.5, @1 ] mutableCopy] ] mutableCopy];
  At(host, row, 2);
  assert(row.selectedIndex == 1);
  Click(host, row, row.pills[3]);
  NSArray *keys = host.keyframes[@(TextParameterSaidWord)];
  assert(keys.count == 2 && [keys[1][0] isEqual:@2] && [keys[1][1] isEqual:@3]);
  At(host, row, 1);
  assert(row.selectedIndex == 1);
  At(host, row, 3);
  assert(row.selectedIndex == 3);
  At(host, row, 2);
  Click(host, row, row.pills[0]);
  assert([host.keyframes[@(TextParameterSaidWord)][1][1] isEqual:@0] && row.selectedIndex == 0);
}

// The row dims while the clip ignores which word is said, and comes back with
// Word by Word on, or with a template that marks the said word.
static void testTheRowDimsWhenIgnored(void) {
  InspectorHost *host = [InspectorHost new];
  TextSaidWordRow *row = Row(host);
  host.values[@(TextParameterWordByWord)] = @NO;
  At(host, row, 1);
  assert(!row.enabled);
  host.values[@(TextParameterWordByWord)] = @YES;
  At(host, row, 1);
  assert(row.enabled);
  host.values[@(TextParameterWordByWord)] = @NO;
  host.values[@(TextParameterLook)] = @"{\"words\": {\"coloured\": true, \"color\": \"#ffcc00\"}}";
  At(host, row, 1);
  assert(row.enabled);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testPillsShowTheSaidWord();
    testPicksSetTheWordAtThePlayhead();
    testKeyframedPicksFollowThePlayhead();
    testTheRowDimsWhenIgnored();
  }
  puts("SaidWordRowTests: pills of the words, the said word lit, picks at the playhead keyframed by the host, and dimming passed");
  return 0;
}
