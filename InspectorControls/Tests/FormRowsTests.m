/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The form rows: colours as hex, pop-ups that show values their items lack,
// switches, list headings, and title bars lining their parts up.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <stdio.h>

#import "ICColorRow.h"
#import "ICTabBar.h"
#import "ICKeyframeControls.h"
#import "ICListItemHeading.h"
#import "ICPopUpRow.h"
#import "ICSwitchRow.h"
#import "ICTitleBar.h"
#import "InspectorTokens.h"

// Hex reads with or without alpha and writes back with it; an unreadable
// entry puts the colour back without reporting, a readable one reports.
static void testColourRowsReadHex(void) {
  assert([ICHexFromColor(ICColorFromHex(@"#FF8000")) isEqualToString:@"#ff8000ff"]);
  assert([ICHexFromColor(ICColorFromHex(@"0000009e")) isEqualToString:@"#0000009e"]);
  assert(!ICColorFromHex(@"#12345") && !ICColorFromHex(@"#zzzzzz"));
  ICColorRow *row = [[ICColorRow alloc] initWithLabel:@"Color"];
  __block NSUInteger reports = 0;
  row.onChange = ^(NSColor *__unused color) {
    ++reports;
  };
  row.hexField.stringValue = @"nonsense";
  [row controlTextDidEndEditing:[NSNotification notificationWithName:@"" object:row.hexField]];
  assert(reports == 0 && [row.hexField.stringValue isEqualToString:@"#ffffffff"]);
  row.hexField.stringValue = @"#102030";
  [row controlTextDidEndEditing:[NSNotification notificationWithName:@"" object:row.hexField]];
  assert(reports == 1 && [ICHexFromColor(row.color) isEqualToString:@"#102030ff"]);
}

// A colour well shows the row's colour, opens nothing until asked to, and a
// colour it reports updates the row's hex and reaches the row's onChange.
static void testColourWellsReportThroughTheRow(void) {
  ICColorRow *row = [[ICColorRow alloc] initWithLabel:@"Color"];
  row.frame = NSMakeRect(0, 0, 320, ICInspectorRowHeight);
  [row layoutSubtreeIfNeeded];
  // The hex is a value field, its text ending where the inspector's values do.
  assert([row.hexField isKindOfClass:ICValueTextField.class] && row.hexField.alignment == NSTextAlignmentRight);
  assert(fabs(NSMaxX(row.hexField.frame) - ICInspectorFieldTextInset - ICInspectorValueEdge(320)) < 0.5);
  row.color = ICColorFromHex(@"#ff000080");
  assert([ICHexFromColor(row.well.color) isEqualToString:@"#ff000080"] && !row.opensColorPanel && !row.well.opensColorPanel);
  row.opensColorPanel = YES;
  assert(row.well.opensColorPanel && !row.well.editing);
  __block NSColor *reported = nil;
  row.onChange = ^(NSColor *color) {
    reported = color;
  };
  row.well.onChange(ICColorFromHex(@"#00ff00ff"));
  assert([row.hexField.stringValue isEqualToString:@"#00ff00ff"] && [ICHexFromColor(reported) isEqualToString:@"#00ff00ff"]);
  assert([ICHexFromColor(row.color) isEqualToString:@"#00ff00ff"]);
}

// A tab bar shows a tab for each title sharing its width, an unknown symbol
// standing in with the fallback; a click selects and reports the tab once,
// setting the selection reports nothing.
static void testTabBarsSelectAndReport(void) {
  ICTabBar *bar = [[ICTabBar alloc] initWithFrame:NSMakeRect(0, 0, 300, ICTabBarHeight)];
  [bar setTitles:@[ @"Outline", @"Shadow", @"Odd" ] symbols:@[ @"pencil.and.outline", @"shadow", @"no.such.symbol" ]];
  [bar layoutSubtreeIfNeeded];
  assert(bar.tabs.count == 3 && bar.selectedIndex == 0 && bar.tabs[2].image);
  assert(fabs(NSWidth(bar.tabs[0].frame) - 100) < 0.5 && fabs(NSMinX(bar.tabs[2].frame) - 200) < 0.5);
  assert(fabs(NSMinY(bar.tabs[0].frame) - (ICTabBarHeight - NSMaxY(bar.tabs[0].frame))) <= 1);
  // Symbols of different heights leave the titles on one line.
  assert(NSEqualRects(bar.tabs[0].frame, NSOffsetRect(bar.tabs[1].frame, -100, 0)));
  __block NSInteger picked = -1, reports = 0;
  bar.onSelect = ^(NSUInteger index) {
    picked = (NSInteger)index;
    ++reports;
  };
  [bar.tabs[1] performClick:nil];
  assert(bar.selectedIndex == 1 && picked == 1 && reports == 1);
  [bar.tabs[1] performClick:nil];
  bar.selectedIndex = 2;
  assert(reports == 1 && bar.selectedIndex == 2);
  // Vertical, the tabs stack down a column from its top, each its symbol
  // beside its title, as tall together as the bar says, and a pick still
  // reports once.
  ICTabBar *column = [[ICTabBar alloc] initWithFrame:NSMakeRect(0, 0, ICTabBarSidebarWidth, 200)];
  [column setTitles:@[ @"Text", @"Outline", @"Shadow" ] symbols:@[ @"textformat.size", @"pencil.and.outline", @"shadow" ]];
  column.vertical = YES;
  [column layoutSubtreeIfNeeded];
  NSArray<NSButton *> *tabs = column.tabs;
  assert(NSMaxY(tabs[0].frame) <= 200 && NSMinY(tabs[0].frame) > NSMaxY(tabs[1].frame) - 1 && NSMinY(tabs[1].frame) > NSMaxY(tabs[2].frame) - 1);
  assert(fabs(NSMinX(tabs[0].frame) - NSMinX(tabs[2].frame)) < 0.5 && tabs[0].imagePosition == NSImageLeading);
  // The symbols start where a panel's title does, a little inside fills that
  // run from the side inset to the column's edge, the first right at its top.
  assert(fabs(NSMinX(tabs[0].frame) - (ICTabBarSideInset + 6)) < 0.5 && NSMaxY(tabs[0].frame) > 200 - ICTabBarRowHeight / 2);
  assert(200 - NSMinY(tabs[2].frame) <= column.verticalHeight && column.verticalHeight < 120);
  __block NSInteger columnPicks = 0;
  column.onSelect = ^(NSUInteger index) {
    columnPicks += index == 2;
  };
  [tabs[2] performClick:nil];
  assert(column.selectedIndex == 2 && columnPicks == 1);
}

// Keyframe controls always show the diamond, and arrows only while animated
// with a keyframe that way; a press on a part shown reports it, a press on a
// part not shown does nothing.
static void testKeyframeControlsShowWhatTheyDo(void) {
  ICKeyframeControls *controls = [[ICKeyframeControls alloc] initWithFrame:NSMakeRect(0, 0, ICKeyframeControlsWidth, ICKeyframeControlsHeight)];
  __block NSMutableArray<NSNumber *> *pressed = [NSMutableArray array];
  controls.onPress = ^(ICKeyframePart part) {
    [pressed addObject:@(part)];
  };
  controls.hasPrevious = controls.hasNext = YES;
  assert([controls showsPart:ICKeyframePartDiamond] && ![controls showsPart:ICKeyframePartPrevious]);
  [controls pressPart:ICKeyframePartPrevious];
  [controls pressPart:ICKeyframePartDiamond];
  assert([pressed isEqualToArray:@[ @(ICKeyframePartDiamond) ]] && ![controls showsPart:ICKeyframePartNext]);
  controls.state = ICKeyframeStateBetween;
  controls.revealed = NO;
  controls.hasNext = NO;
  assert([controls showsPart:ICKeyframePartDiamond] && [controls showsPart:ICKeyframePartPrevious] && ![controls showsPart:ICKeyframePartNext]);
  [controls pressPart:ICKeyframePartNext];
  [controls pressPart:ICKeyframePartPrevious];
  assert([pressed isEqualToArray:(@[ @(ICKeyframePartDiamond), @(ICKeyframePartPrevious) ])]);
  // A right click on the diamond opens the owner's menu; elsewhere none.
  NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Speed"];
  controls.diamondMenu = ^NSMenu * {
    return menu;
  };
  NSEvent * (^rightClick)(CGFloat) = ^NSEvent *(CGFloat x) {
    return [NSEvent mouseEventWithType:NSEventTypeRightMouseDown location:NSMakePoint(x, ICKeyframeControlsHeight / 2) modifierFlags:0
                             timestamp:0 windowNumber:0 context:nil eventNumber:0 clickCount:1 pressure:1];
  };
  assert([controls menuForEvent:rightClick(ICKeyframeControlsWidth - 9)] == menu && ![controls menuForEvent:rightClick(9)]);
}

// A value the items lack shows as an extra item, and picking reports it.
static void testPopUpRowsShowAnyValue(void) {
  ICPopUpRow *row = [[ICPopUpRow alloc] initWithLabel:@"In" items:@[ @"None", @"Fade" ]];
  row.selection = @"Custom";
  assert([row.selection isEqualToString:@"Custom"] && row.popUp.numberOfItems == 3);
  row.selection = @"Fade";
  assert(row.popUp.numberOfItems == 2);
  __block NSString *picked = nil;
  row.onChange = ^(NSString *selection) {
    picked = selection;
  };
  [row.popUp selectItemWithTitle:@"None"];
  [row.popUp sendAction:row.popUp.action to:row.popUp.target];
  assert([picked isEqualToString:@"None"]);
}

// Switches report their state; list headings disable moves past the ends.
static void testSwitchesAndListHeadings(void) {
  ICSwitchRow *row = [[ICSwitchRow alloc] initWithTitle:@"Outline"];
  __block NSInteger state = -1;
  row.onChange = ^(BOOL on) {
    state = on;
  };
  [row.checkbox performClick:nil];
  assert(row.on && state == 1);
  ICListItemHeading *heading = [[ICListItemHeading alloc] initWithTitle:@"Glow" canMoveForward:NO canMoveBack:YES];
  assert(!heading.forwardButton.enabled && heading.backButton.enabled);
  __block NSInteger moved = -1;
  __block BOOL removed = NO;
  heading.onMove = ^(BOOL forward) {
    moved = forward;
  };
  heading.onRemove = ^{
    removed = YES;
  };
  [heading.backButton performClick:nil];
  [heading.removeButton performClick:nil];
  assert(moved == 0 && removed);
}

// The title bar centres its parts on one line, the accessory filling the
// space between the label and the button, the button at the trailing inset.
static void testTitleBarsLineUp(void) {
  NSButton *button = [ICTitleBar buttonWithTitle:@"Creator…" target:nil action:nil];
  NSSearchField *search = [[NSSearchField alloc] initWithFrame:NSMakeRect(0, 0, 10, 20)];
  ICTitleBar *bar = [[ICTitleBar alloc] initWithTitle:@"Template" accessory:search button:button];
  bar.frameSize = NSMakeSize(380, ICInspectorRowHeight);
  assert(NSMaxX(button.frame) == 380 - ICInspectorTrailingInset);
  assert(NSMinX(search.frame) > NSMaxX(bar.titleLabel.frame) && NSMaxX(search.frame) < NSMinX(button.frame));
  CGFloat middle = NSMidY(bar.titleLabel.frame);
  assert(fabs(NSMidY(search.frame) - middle) <= 0.5 && fabs(NSMidY(button.frame) - middle) <= 0.5);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testColourRowsReadHex();
    testColourWellsReportThroughTheRow();
    testTabBarsSelectAndReport();
    testKeyframeControlsShowWhatTheyDo();
    testPopUpRowsShowAnyValue();
    testSwitchesAndListHeadings();
    testTitleBarsLineUp();
  }
  puts("FormRowsTests: hex colours, colour wells, tab bars, keyframe controls, pop-ups with any value, switches, list headings and title bars passed");
  return 0;
}
