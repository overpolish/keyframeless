/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The Style panel: what a template offers, a tab for each layer, front first;
// values updated in place; an edit written to the clip's look in one undo
// step.
#import "InspectorHost.h"
#import "TextLookJSON.h"
#import "TextParameters.h"
#import "TextStylePanel.h"
#import "TextShaderLibrary.h"
#import "TextStyleRow.h"
#import "TextStyleSlotValue.h"

#import <assert.h>
#import <stdio.h>

static NSString *const TextShadowLook =
    @"{\"layers\": [{\"shader\": \"shadow\", \"values\": {\"uColor\": \"#00000066\"}, \"expose\": [\"uColor\"]},"
    @" {\"shader\": \"outline\", \"values\": {\"uColor\": \"#ff0000\", \"uWidth\": 0.04}, \"expose\": [\"uColor\"]},"
    @" {\"shader\": \"face\"}]}";

static NSString *Hex(NSView *row) {
  return ((ICColorRow *)row).hexField.stringValue;
}

// Two layers offering controls show as tabs, the front layer's first and
// selected, each with its shader's symbol; picking a tab shows its rows and
// reports it; a new value with the same controls updates the rows in place;
// the panel asks for its tallest layer's rows and the bar. One layer's shows
// under a heading with no bar, and a look offering nothing says so.
static void testTabsShowOneLayerAtATime(void) {
  TextStylePanel *panel = [[TextStylePanel alloc] initWithFrame:NSMakeRect(0, 0, 320, 400)];
  __block NSString *picked = nil;
  panel.onSelectGroup = ^(NSString *title) {
    picked = title;
  };
  [panel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  NSArray<NSView *> *rows = panel.rows;
  assert(rows.count == 2 && [rows[0] isKindOfClass:ICColorRow.class] && ((ICColorRow *)rows[0]).opensColorPanel);
  assert([Hex(rows[0]) isEqualToString:@"#ff0000ff"] && [Hex(rows[1]) isEqualToString:@"#00000066"]);
  // Rows line up with the panel's title and end at the keyframe column, the
  // panel's margin and a keyframe button from its right edge, with no room
  // kept for the inspector's gutters.
  ICColorRow *first = (ICColorRow *)rows[0];
  [first layoutSubtreeIfNeeded];
  NSRect label = [panel convertRect:first.titleLabel.frame fromView:first];
  NSRect hex = [panel convertRect:first.hexField.frame fromView:first];
  assert(fabs(NSMinX(label) - 14) < 0.5 && fabs(NSMaxX(hex) - ICInspectorFieldTextInset - (320 - 14 - 24)) < 0.5);
  assert(fabs(NSMaxX([panel convertRect:first.well.frame fromView:first]) + 6 - NSMinX(hex)) < 0.5);
  ICTabBar *bar = panel.tabBar;
  assert(bar.tabs.count == 2 && [bar.tabs[0].title isEqualToString:@"Outline"] && [bar.tabs[1].title isEqualToString:@"Shadow"]);
  assert(bar.selectedIndex == 0 && rows[0].window == nil && [rows[0] isDescendantOf:panel]);
  [bar.tabs[1] performClick:nil];
  assert([picked isEqualToString:@"Shadow"] && [panel.selectedGroup isEqualToString:@"Shadow"] && [rows[1] isDescendantOf:panel]);
  assert(![rows[0] isDescendantOf:panel]);
  assert(fabs(panel.preferredHeight - (8 + ICInspectorRowHeight + 8 + ICTabBarHeight)) < 0.5);
  NSString *bluer = [TextShadowLook stringByReplacingOccurrencesOfString:@"#ff0000" withString:@"#0000ff"];
  [panel showLook:[TextLook lookWithJSONString:bluer]];
  assert(panel.rows[0] == rows[0] && [Hex(rows[0]) isEqualToString:@"#0000ffff"] && [panel.selectedGroup isEqualToString:@"Shadow"]);
  NSString *outlineOnly = [TextShadowLook stringByReplacingOccurrencesOfString:@"\"values\": {\"uColor\": \"#00000066\"}, \"expose\": [\"uColor\"]"
                                                                    withString:@"\"values\": {\"uColor\": \"#00000066\"}"];
  [panel showLook:[TextLook lookWithJSONString:outlineOnly]];
  assert(!panel.tabBar && panel.rows.count == 1 && [((NSTextField *)panel.placeholder).stringValue isEqualToString:@"Outline"]);
  [panel showLook:[TextLook lookWithJSONString:@"{\"layers\": [{\"shader\": \"face\"}]}"]];
  assert(!panel.rows.count && [panel.placeholder isKindOfClass:ICEmptyState.class] && !panel.tabBar);
}

// Changing the outline's colour rewrites that value in the clip's Look
// parameter, once, in one host action and one undo step named for it, and
// leaves the rest of the look as it was.
static void testEditsRewriteTheLook(void) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterLook)] = TextShadowLook;
  host.values[@(TextParameterTemplate)] = @2;
  TextStyleRow *row = [[TextStyleRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  [row.stylePanel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  ICColorRow *outline = (ICColorRow *)row.stylePanel.rows[0];
  outline.onChange([NSColor colorWithSRGBRed:0 green:1 blue:0 alpha:1]);
  assert(host.writes == 1 && host.depthAtWrite == 1 && host.undoDepthAtWrite == 1);
  assert([host.undoName isEqualToString:@"Outline Color"]);
  TextLook *written = [TextLook lookWithJSONString:host.values[@(TextParameterLook)]];
  assert([written.layers[1] valueNamed:@"uColor" fallback:0].y == 1 && [written.layers[1] valueNamed:@"uWidth" fallback:0].x == 0.04f);
  assert(fabsf([written.layers[0] valueNamed:@"uColor" fallback:0].w - 0.4f) < 0.01f && [written.layers[1].exposed isEqualToArray:@[ @"uColor" ]]);
}

// Each control has one keyframe button, at the panel's right margin on its
// first row; a press reports the control, and a keyframed control's button
// shows it.
static void testKeyframeButtonsReportTheirControl(void) {
  TextStylePanel *panel = [[TextStylePanel alloc] initWithFrame:NSMakeRect(0, 0, 320, 400)];
  [panel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  NSArray<NSButton *> *buttons = panel.keyframeButtons;
  assert(buttons.count == 2 && fabs(NSMaxX(buttons[0].frame) - (320 - 14)) < 0.5);
  __block NSUInteger keyedLayer = NSNotFound;
  __block NSString *keyedName = nil;
  panel.onKeyframe = ^(NSUInteger layerIndex, SSParameter *parameter) {
    keyedLayer = layerIndex;
    keyedName = parameter.name;
  };
  [buttons[0] performClick:nil];
  assert(keyedLayer == 1 && [keyedName isEqualToString:@"uColor"]);
  assert(buttons[0].state == NSControlStateValueOff && buttons[1].state == NSControlStateValueOff);
  panel.animatedControls = [NSSet setWithObject:@"0:uColor"];
  assert(buttons[0].state == NSControlStateValueOff && buttons[1].state == NSControlStateValueOn);
}

// The Style row's keyframe button claims a slot for the control at the
// playhead, keyed with the value the panel shows, in one undo step named for
// it.
static void testKeyframeButtonsClaimSlots(void) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterLook)] = TextShadowLook;
  host.values[@(TextParameterTemplate)] = @0;
  host.values[@(TextParameterStyleSlots)] = @"";
  host.values[@(TextParameterStyleSlotFirst)] = [TextStyleSlotValue emptyValue];
  host.flags[@(TextParameterStyleSlotFirst)] = @(kFxParameterFlag_HIDDEN);
  TextStyleRow *row = [[TextStyleRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  [row.stylePanel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  [row.stylePanel.keyframeButtons[0] performClick:nil];
  assert([host.undoName isEqualToString:@"Keyframe Outline Color"] && host.undoDepthAtWrite == 1);
  assert([host.values[@(TextParameterStyleSlots)] isEqualToString:@"31"] && host.keyframes[@(TextParameterStyleSlotFirst)].count == 1);
  TextStyleSlotValue *keyed = host.keyframes[@(TextParameterStyleSlotFirst)][0][1];
  assert([keyed.control isEqualToString:@"1:uColor"] && keyed.value.x == 1 && keyed.value.y == 0);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    [TextShaderLibrary useDirectory:[NSURL fileURLWithPath:@(getenv("KF_SHADERS"))]];
    testTabsShowOneLayerAtATime();
    testKeyframeButtonsReportTheirControl();
    testKeyframeButtonsClaimSlots();
    testEditsRewriteTheLook();
  }
  puts("StylePanelTests: a tab for each layer offering controls, values in place, edits written to the look in one undo step, keyframe buttons claiming slots passed");
  return 0;
}
