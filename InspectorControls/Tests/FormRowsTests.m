/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The form rows: colours as hex, pop-ups that show values their items lack,
// switches, list headings, title bars lining their parts up, and button rows.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <stdio.h>

#import "ICButtonRow.h"
#import "ICColorRow.h"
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

// A button row presses through to its action, its button in the control
// column.
static void testButtonRowsPress(void) {
  ICButtonRow *row = [[ICButtonRow alloc] initWithLabel:@"" title:@"Edit Code…"];
  row.frame = NSMakeRect(0, 0, 360, 24);
  __block NSUInteger presses = 0;
  row.onPress = ^{
    ++presses;
  };
  [row.button performClick:nil];
  assert(presses == 1 && NSMinX(row.button.frame) == row.controlX);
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
    testPopUpRowsShowAnyValue();
    testSwitchesAndListHeadings();
    testTitleBarsLineUp();
    testButtonRowsPress();
  }
  puts("FormRowsTests: hex colours, pop-ups with any value, switches, list headings, title bars and button rows passed");
  return 0;
}
