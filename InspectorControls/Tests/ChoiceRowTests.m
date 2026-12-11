/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "ICChoiceRow.h"
#import "InspectorTokens.h"

#import <assert.h>
#import <math.h>
#import <stdio.h>

static ICChoiceRow *AlignmentRow(void) {
  return [[ICChoiceRow alloc] initWithLabel:@"Alignment"
                                     groups:@[
                                       @[
                                         [[ICChoice alloc] initWithSymbolName:@"text.alignleft" label:@"Left"],
                                         [[ICChoice alloc] initWithSymbolName:@"text.aligncenter" label:@"Centre"],
                                         [[ICChoice alloc] initWithSymbolName:@"text.alignright" label:@"Right"],
                                       ],
                                       @[
                                         [[ICChoice alloc] initWithSymbolName:@"align.vertical.top" label:@"Top"],
                                         [[ICChoice alloc] initWithSymbolName:@"align.vertical.bottom" label:@"Bottom"],
                                       ],
                                     ]];
}

// Each group shows one icon per option, labelled for VoiceOver and the
// tooltip, with nothing chosen until the plugin says so. A choice is marked in
// the host's accent, not the user's system accent.
static void testGroupsShowTheirOptions(void) {
  ICChoiceRow *row = AlignmentRow();
  assert(row.groups.count == 2 && row.groups[0].segmentCount == 3 && row.groups[1].segmentCount == 2);
  assert([[row.groups[0] toolTipForSegment:2] isEqualToString:@"Right"]);
  assert([[row.groups[1] imageForSegment:1].accessibilityDescription isEqualToString:@"Bottom"]);
  assert([row selectedIndexInGroup:0] == -1 && [row selectedIndexInGroup:5] == -1);
}

// A chosen icon shows in the host's accent as drawn in a dark inspector: the
// bezel colour makes up for AppKit lightening it, which a change in macOS
// could undo.
static void testChoiceDrawsInTheHostAccent(void) {
  ICChoiceRow *row = AlignmentRow();
  [row selectIndex:0 inGroup:0];
  NSSegmentedControl *control = row.groups[0];
  NSView *host = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, NSWidth(control.frame) + 10, NSHeight(control.frame) + 10)];
  host.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
  [host addSubview:control];
  control.frameOrigin = NSMakePoint(5, 5);
  NSBitmapImageRep *drawn = [host bitmapImageRepForCachingDisplayInRect:host.bounds];
  [host cacheDisplayInRect:host.bounds toBitmapImageRep:drawn];
  drawn = [drawn bitmapImageRepByConvertingToColorSpace:NSColorSpace.sRGBColorSpace
                                        renderingIntent:NSColorRenderingIntentDefault];
  // Inside the first segment's bezel, clear of its icon.
  NSColor *bezel = [drawn colorAtX:(NSInteger)(8 * drawn.pixelsWide / NSWidth(host.bounds)) y:drawn.pixelsHigh / 2];
  NSColor *accent = ICInspectorTokens.accentMatchingHost;
  assert(fabs(bezel.redComponent - accent.redComponent) * 255 <= 2);
  assert(fabs(bezel.greenComponent - accent.greenComponent) * 255 <= 2);
  assert(fabs(bezel.blueComponent - accent.blueComponent) * 255 <= 2);
}

// A pick reports its group and index; showing a choice from the host does
// not, and an index outside the group clears the group.
static void testPicksReportAndRefreshesDoNot(void) {
  ICChoiceRow *row = AlignmentRow();
  NSMutableArray<NSString *> *picks = [NSMutableArray array];
  row.onChoice = ^(NSUInteger group, NSInteger index) {
    [picks addObject:[NSString stringWithFormat:@"%lu:%ld", (unsigned long)group, (long)index]];
  };
  [row selectIndex:1 inGroup:0];
  [row selectIndex:0 inGroup:1];
  assert(picks.count == 0 && [row selectedIndexInGroup:0] == 1 && [row selectedIndexInGroup:1] == 0);
  row.groups[1].selectedSegment = 1;
  [row.groups[1] sendAction:row.groups[1].action to:row.groups[1].target];
  assert([picks isEqualToArray:@[ @"1:1" ]]);
  [row selectIndex:7 inGroup:0];
  assert([row selectedIndexInGroup:0] == -1);
}

static void testEnabledState(void) {
  ICChoiceRow *row = AlignmentRow();
  row.enabled = NO;
  assert(!row.groups[0].enabled && !row.groups[1].enabled);
  assert([row.titleLabel.textColor isEqual:ICInspectorTokens.disabledTextColor]);
  row.enabled = YES;
  assert(row.groups[0].enabled && row.groups[1].enabled);
}

// The groups start at the value column, in order, apart, and inside the row.
static void testLayoutKeepsToTheValueColumn(void) {
  ICChoiceRow *row = AlignmentRow();
  row.frame = NSMakeRect(0, 0, 400, ICInspectorRowHeight);
  [row layout];
  NSRect first = row.groups[0].frame, second = row.groups[1].frame;
  assert(NSMinX(first) >= NSMaxX(row.titleLabel.frame) && NSMaxX(first) < NSMinX(second));
  assert(NSMaxX(second) <= 400 && NSMinY(first) >= 0 && NSMaxY(first) <= ICInspectorRowHeight + 1);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testGroupsShowTheirOptions();
    testChoiceDrawsInTheHostAccent();
    testPicksReportAndRefreshesDoNot();
    testEnabledState();
    testLayoutKeepsToTheValueColumn();
  }
  puts("ChoiceRowTests: options, picks, refreshes, enabled state and layout passed");
  return 0;
}
