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
  host.values[@(TextParameterWord)] = @0;
  return [[TextSaidWordRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
}

static void At(InspectorHost *host, TextSaidWordRow *row, double seconds) {
  host.time = CMTimeMakeWithSeconds(seconds, 600);
  [row refreshInspectorValuesInAction:host];
}

// A click, the edit it queues off the main thread, then the refresh the
// inspector clock runs after it.
static void Click(InspectorHost *host, TextSaidWordRow *row, NSButton *button) {
  [button performClick:nil];
  NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:5];
  while (row.editing && limit.timeIntervalSinceNow > 0)
    [NSRunLoop.mainRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
  assert(!row.editing);
  [row refreshInspectorValuesInAction:host];
}

// The pills are Auto and the text's words, punctuation and markup left out;
// Auto lights while the words are paced, and the word said at the playhead
// once Said Word picks one; none lights before the first or past the last.
static void testPillsShowTheSaidWord(void) {
  InspectorHost *host = [InspectorHost new];
  TextSaidWordRow *row = Row(host);
  At(host, row, 1);
  NSArray *titles = @[ @"Auto", @"Hello", @"big", @"world" ];
  assert([row.titles isEqualToArray:titles] && row.selectedIndex == 0 && !row.keyframeButton.keyed);
  host.values[@(TextParameterWord)] = @2;
  At(host, row, 1);
  assert(row.selectedIndex == 2);
  host.values[@(TextParameterWord)] = @4;
  At(host, row, 1);
  assert(row.selectedIndex == -1);
}

// Without keyframes a pick sets the word for the whole clip, as dragging a
// host slider does, in one undo step named for it.
static void testPicksSetTheWholeClipUntilKeyframed(void) {
  InspectorHost *host = [InspectorHost new];
  TextSaidWordRow *row = Row(host);
  At(host, row, 1);
  Click(host, row, row.pills[3]);
  assert([host.values[@(TextParameterWord)] isEqual:@3] && !host.keyframes[@(TextParameterWord)].count);
  assert(host.depthAtWrite == 1 && host.undoDepthAtWrite == 1 && [host.undoName isEqualToString:@"Said Word"]);
  assert(row.selectedIndex == 3);
}

// The keyframe button keys the word at the playhead and fills; once keyed, a
// pick elsewhere adds a keyframe there holding its word, and the pills follow
// the playhead between them; the button takes the keyframe at the playhead
// away; Auto takes every keyframe away and paces the words again.
static void testKeyframesFollowThePlayhead(void) {
  InspectorHost *host = [InspectorHost new];
  TextSaidWordRow *row = Row(host);
  host.values[@(TextParameterWord)] = @1;
  At(host, row, 0.5);
  Click(host, row, row.keyframeButton);
  NSArray *keys = host.keyframes[@(TextParameterWord)];
  assert(keys.count == 1 && [keys[0][1] isEqual:@1] && row.keyframeButton.keyed);
  assert([host.undoName isEqualToString:@"Said Word Keyframe"]);
  At(host, row, 2);
  assert(!row.keyframeButton.keyed && row.selectedIndex == 1);
  Click(host, row, row.pills[3]);
  keys = host.keyframes[@(TextParameterWord)];
  assert(keys.count == 2 && [keys[1][0] isEqual:@2] && [keys[1][1] isEqual:@3] && row.keyframeButton.keyed);
  At(host, row, 1);
  assert(row.selectedIndex == 1 && !row.keyframeButton.keyed);
  At(host, row, 3);
  assert(row.selectedIndex == 3);
  At(host, row, 2);
  Click(host, row, row.keyframeButton);
  assert(host.keyframes[@(TextParameterWord)].count == 1 && !row.keyframeButton.keyed);
  Click(host, row, row.pills[0]);
  assert(!host.keyframes[@(TextParameterWord)].count && [host.values[@(TextParameterWord)] isEqual:@0]);
  assert(row.selectedIndex == 0);
}

// The refresh tick never asks the host about keyframes, and edits ask off the
// main thread: Final Cut Pro answers keyframe calls on its main thread, which
// may be waiting on the inspector's, and the two hung each other. While an
// edit is on its way the tick leaves the picked pill lit.
static void testKeyframesAreNeverAskedOnTheMainThread(void) {
  InspectorHost *host = [InspectorHost new];
  TextSaidWordRow *row = Row(host);
  host.keyframes[@(TextParameterWord)] = [@[ [@[ @0.5, @2 ] mutableCopy] ] mutableCopy];
  for (int i = 0; i < 5; ++i) At(host, row, i * 0.5);
  assert(host.keyframeQueries == 0 && row.selectedIndex == 2);
  host.mainThreadKeyframeQueries = 0;
  [row.pills[1] performClick:nil];
  assert(row.editing && row.selectedIndex == 1);
  [row refreshInspectorValuesInAction:host];
  assert(row.selectedIndex == 1);
  Click(host, row, row.keyframeButton);
  assert(host.keyframeQueries > 0 && host.mainThreadKeyframeQueries == 0);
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
    testPicksSetTheWholeClipUntilKeyframed();
    testKeyframesFollowThePlayhead();
    testTheRowDimsWhenIgnored();
    testKeyframesAreNeverAskedOnTheMainThread();
  }
  puts("SaidWordRowTests: pills of the words, the said word lit, whole-clip picks, keyframes at the playhead, Auto and dimming passed");
  return 0;
}
