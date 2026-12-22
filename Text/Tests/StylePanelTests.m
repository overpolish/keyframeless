/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The Style panel: what a template offers, a tab for each layer, front first;
// values updated in place; an edit written to the clip's look in one undo
// step.
#import "InspectorHost.h"
#import "TextExposure.h"
#import "TextLookJSON.h"
#import "TextParameters.h"
#import "TextStylePanel.h"
#import "TextShaderLibrary.h"
#import "TextStyleRow.h"
#import "TextStyleSlots.h"

#import <assert.h>
#import <stdio.h>

static NSString *const TextShadowLook =
    @"{\"layers\": [{\"shader\": \"shadow\", \"values\": {\"uColor\": \"#00000066\"}, \"expose\": [\"uColor\"]},"
    @" {\"shader\": \"outline\", \"values\": {\"uColor\": \"#ff0000\", \"uWidth\": 0.04}, \"expose\": [\"uColor\"]},"
    @" {\"shader\": \"face\"}]}";

static NSString *Hex(NSView *row) {
  return ((ICColorRow *)row).hexField.stringValue;
}

// The Text group's Size and two layers offering controls show as tabs, Text
// first and selected, then the front layer's, each with its symbol; picking a
// tab shows its rows and reports it; a new value with the same controls
// updates the rows in place; the panel asks for its tallest group's rows and
// the bar. A look offering nothing shows Size alone under a heading.
static void testTabsShowOneLayerAtATime(void) {
  TextStylePanel *panel = [[TextStylePanel alloc] initWithFrame:NSMakeRect(0, 0, 320, 400)];
  __block NSString *picked = nil;
  panel.onSelectGroup = ^(NSString *title) {
    picked = title;
  };
  [panel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  NSArray<NSView *> *rows = panel.rows;
  assert(rows.count == 3 && [rows[0] isKindOfClass:ICSliderRow.class] && [rows[1] isKindOfClass:ICColorRow.class]);
  assert(((ICColorRow *)rows[1]).opensColorPanel);
  assert([Hex(rows[1]) isEqualToString:@"#ff0000ff"] && [Hex(rows[2]) isEqualToString:@"#00000066"]);
  // Rows line up with the panel's title and end at the keyframe column, the
  // panel's margin and a keyframe button from its right edge, with no room
  // kept for the inspector's gutters.
  panel.selectedGroup = @"Outline";
  ICColorRow *first = (ICColorRow *)rows[1];
  [first layoutSubtreeIfNeeded];
  NSView *group = first.superview;
  NSRect label = [group convertRect:first.titleLabel.frame fromView:first];
  NSRect hex = [group convertRect:first.hexField.frame fromView:first];
  // Beside the tab column the labels start as far past it as its tabs start
  // in from the panel's edge.
  assert(fabs(NSMinX(label) - ICTabBarSideInset) < 0.5 && fabs(NSMaxX(hex) - ICInspectorFieldTextInset - (320 - 14 - ICKeyframeControlsWidth - 6)) < 0.5);
  assert(fabs(NSMaxX([group convertRect:first.well.frame fromView:first]) + 6 - NSMinX(hex)) < 0.5);
  panel.selectedGroup = @"Text";
  ICTabBar *bar = panel.tabBar;
  assert(bar.tabs.count == 3 && [bar.tabs[0].title isEqualToString:@"Text"] && [bar.tabs[1].title isEqualToString:@"Outline"]);
  assert([bar.tabs[2].title isEqualToString:@"Shadow"]);
  assert(bar.selectedIndex == 0 && rows[0].window == nil && [rows[0] isDescendantOf:panel] && ![rows[1] isDescendantOf:panel]);
  [bar.tabs[2] performClick:nil];
  assert([picked isEqualToString:@"Shadow"] && [panel.selectedGroup isEqualToString:@"Shadow"] && [rows[2] isDescendantOf:panel]);
  assert(![rows[0] isDescendantOf:panel] && ![rows[1] isDescendantOf:panel]);
  // The tabs run down a column at the left, and the panel asks to be as wide
  // as the controls and the column and as tall as the tab shown, never
  // shorter than the column.
  assert(NSMinX(bar.frame) == 0 && NSWidth(bar.frame) == ICTabBarSidebarWidth && bar.vertical);
  NSSize size = panel.preferredSize;
  CGFloat shown = NSHeight(rows[2].superview.frame);
  assert(size.width == 320 + ICTabBarSidebarWidth && fabs(size.height - MAX(shown, bar.verticalHeight)) < 0.5);
  // A taller tab asks for more, and a shorter one for less again.
  NSView *shadowGroup = rows[2].superview;
  shadowGroup.frame = NSMakeRect(0, 0, NSWidth(shadowGroup.frame), 300);
  assert(fabs(panel.preferredSize.height - 300) < 0.5);
  panel.selectedGroup = @"Text";
  assert(fabs(panel.preferredSize.height - bar.verticalHeight) < 0.5);
  panel.selectedGroup = @"Shadow";
  shadowGroup.frame = NSMakeRect(0, 0, NSWidth(shadowGroup.frame), shown);
  NSString *bluer = [TextShadowLook stringByReplacingOccurrencesOfString:@"#ff0000" withString:@"#0000ff"];
  [panel showLook:[TextLook lookWithJSONString:bluer]];
  assert(panel.rows[1] == rows[1] && [Hex(rows[1]) isEqualToString:@"#0000ffff"] && [panel.selectedGroup isEqualToString:@"Shadow"]);
  NSString *outlineOnly = [TextShadowLook stringByReplacingOccurrencesOfString:@"\"values\": {\"uColor\": \"#00000066\"}, \"expose\": [\"uColor\"]"
                                                                    withString:@"\"values\": {\"uColor\": \"#00000066\"}"];
  [panel showLook:[TextLook lookWithJSONString:outlineOnly]];
  assert(panel.tabBar.tabs.count == 2 && panel.rows.count == 2);
  [panel showLook:[TextLook lookWithJSONString:@"{\"layers\": [{\"shader\": \"face\"}]}"]];
  assert(!panel.tabBar && panel.rows.count == 1 && [((NSTextField *)panel.placeholder).stringValue isEqualToString:@"Text"]);
  assert(panel.preferredSize.width == 320 && fabs(panel.preferredSize.height - NSHeight(panel.rows[0].superview.frame)) < 0.5);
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
  ICColorRow *outline = (ICColorRow *)row.stylePanel.rows[1];
  outline.onChange([NSColor colorWithSRGBRed:0 green:1 blue:0 alpha:1]);
  assert(host.writes == 1 && host.depthAtWrite == 1 && host.undoDepthAtWrite == 1);
  assert([host.undoName isEqualToString:@"Outline Color"]);
  TextLook *written = [TextLook lookWithJSONString:host.values[@(TextParameterLook)]];
  assert([written.layers[1] valueNamed:@"uColor" fallback:0].y == 1 && [written.layers[1] valueNamed:@"uWidth" fallback:0].x == 0.04f);
  assert(fabsf([written.layers[0] valueNamed:@"uColor" fallback:0].w - 0.4f) < 0.01f && [written.layers[1].exposed isEqualToArray:@[ @"uColor" ]]);
}

// Each control has keyframe controls at the panel's right margin on its first
// row, over the rows, so a click there reaches them; a press reports the
// control and the part; keyframes show whether the playhead is on one, how
// its value arrives and leaves, and which way there are more.
// A menu's item names, without the icons their titles lead with.
static NSArray<NSString *> *Names(NSMenu *menu) {
  NSMutableArray<NSString *> *names = [NSMutableArray array];
  for (NSMenuItem *item in menu.itemArray)
    [names addObject:[item.title stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"\uFFFC\u2002"]]];
  return names;
}

static void testKeyframeControlsReportTheirControl(void) {
  TextStylePanel *panel = [[TextStylePanel alloc] initWithFrame:NSMakeRect(0, 0, 320, 400)];
  NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(900, 300, 320, 400)
                                                 styleMask:NSWindowStyleMaskBorderless
                                                   backing:NSBackingStoreBuffered
                                                     defer:NO];
  window.releasedWhenClosed = NO;
  [window.contentView addSubview:panel];
  [window orderFront:nil];
  [panel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  NSArray<ICKeyframeControls *> *controls = panel.keyframeControls;
  assert(controls.count == 3 && fabs(NSMaxX(controls[1].frame) - (320 - 14)) < 0.5);
  NSView *group = controls[1].superview;
  NSPoint middle = NSMakePoint(NSMidX(controls[1].frame), NSMidY(controls[1].frame));
  assert([group hitTest:[group convertPoint:middle toView:group.superview]] == controls[1]);
  __block NSUInteger keyedLayer = NSNotFound;
  __block ICKeyframePart keyedPart = ICKeyframePartNext;
  panel.onKeyframe = ^(NSUInteger layerIndex, SSParameter *parameter, ICKeyframePart part) {
    keyedLayer = [parameter.name isEqualToString:@"uColor"] ? layerIndex : NSNotFound;
    keyedPart = part;
  };
  [controls[1] pressPart:ICKeyframePartDiamond];
  assert(keyedLayer == 1 && keyedPart == ICKeyframePartDiamond);
  // Keyposes sit off the clip's frames; within half a frame is on one.
  KFPose *pose = [KFPose keyposeWithValues:@[ @0, @0, @0, @1 ]];
  NSArray *keyposes = @[ [KFKeypose keyposeAt:1 pose:pose], [KFKeypose keyposeAt:2.996 pose:pose] ];
  [panel showKeyframes:@{@"0:uColor" : keyposes} at:3 frame:1.0 / 60];
  assert(controls[1].state == ICKeyframeStateNone && controls[2].state == ICKeyframeStateOn);
  assert(controls[2].hasPrevious && !controls[2].hasNext);
  // A keypose after the first shows its Smooth arrival round and its hold
  // square; the first, which nothing moves into, a point.
  assert(controls[2].arrival == ICKeyframeEdgeRound && controls[2].departure == ICKeyframeEdgeSquare);
  [panel showKeyframes:@{@"0:uColor" : keyposes} at:1 frame:1.0 / 60];
  assert(controls[2].arrival == ICKeyframeEdgePoint && controls[2].departure == ICKeyframeEdgeSquare);
  [panel showKeyframes:@{@"0:uColor" : keyposes} at:3 frame:1.0 / 60];
  // On a keypose the diamond's menu offers Delete Keyframe, led by its icon,
  // which deletes once the menu has closed, and the keypose's In and Out,
  // whose choices reach the row from the main queue and show in the menu at
  // once, as it stays open.
  NSMenu *onKeyframe = controls[2].diamondMenu();
  assert([Names(onKeyframe) isEqualToArray:(@[ @"Delete Keyframe", @"", @"In", @"Out" ])] && onKeyframe.itemArray[2].enabled);
  __block NSString *chosen = nil;
  __block KFPose * (^change)(KFPose *) = nil;
  __block double chosenAt = 0;
  panel.onKeyposeChoice = ^(NSUInteger layerIndex, SSParameter *parameter, double seconds, NSString *undoName, KFPose * (^choice)(KFPose *)) {
    chosen = layerIndex == 0 && [parameter.name isEqualToString:@"uColor"] ? undoName : @"elsewhere";
    chosenAt = seconds;
    change = choice;
  };
  NSMenu *in = onKeyframe.itemArray[2].submenu;
  NSMenuItem *slow = in.itemArray[(NSUInteger)[in indexOfItemWithTitle:@"Slow"]];
  [in performActionForItemAtIndex:[in indexOfItem:slow]];
  assert(!chosen && slow.state == NSControlStateValueOn);
  [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
  assert([chosen isEqualToString:@"Set In"] && chosenAt == 2.996 && change(pose).timing.duration == 1);
  assert([onKeyframe.itemArray[0].attributedTitle containsAttachmentsInRange:NSMakeRange(0, 1)]);
  __block double deletedAt = 0;
  panel.onDeleteKeypose = ^(NSUInteger layerIndex, SSParameter *__unused parameter, double seconds) {
    deletedAt = layerIndex == 0 ? seconds : -1;
  };
  [onKeyframe performActionForItemAtIndex:0];
  assert(deletedAt == 0);
  [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
  assert(deletedAt == 2.996);
  // The keyframed control has its timing strip under its rows, the clip
  // across it, and the strip's presses reach the panel's owner.
  NSArray<KFTimingStrip *> *strips = panel.timingStrips;
  // The strip that appeared asked the panel to ease to its new size.
  __block BOOL eased = NO;
  panel.onPreferredSize = ^(NSSize __unused size, BOOL animated) {
    eased = animated;
  };
  [panel showKeyframes:@{} at:3 frame:1.0 / 60];
  [panel showKeyframes:@{@"0:uColor" : keyposes} at:3 frame:1.0 / 60];
  assert(eased && !panel.timingStrips[2].hidden);
  assert(strips.count == 3 && strips[0].hidden && strips[1].hidden && !strips[2].hidden);
  NSView *shadowGroup = strips[2].superview;
  assert(NSMinY(strips[2].frame) >= NSMaxY(controls[2].frame) && NSMaxY(strips[2].frame) < NSHeight(shadowGroup.frame));
  [panel showClipFrom:0 to:10];
  assert(strips[2].clipEnd == 10 && strips[2].keyposes.count == 2 && strips[2].playhead == 3);
  __block NSString *heard = nil;
  panel.onSeek = ^(double seconds) {
    heard = [NSString stringWithFormat:@"seek %g", seconds];
  };
  panel.onMoveKeypose = ^(NSUInteger layerIndex, SSParameter *__unused parameter, double from, double to) {
    heard = [NSString stringWithFormat:@"move %lu %g %g", (unsigned long)layerIndex, from, to];
  };
  strips[2].onSeek(4);
  assert([heard isEqualToString:@"seek 4"]);
  strips[2].onMove(1, 2);
  assert([heard isEqualToString:@"move 0 1 2"]);
  strips[2].onLength(2.996, 0.25);
  assert([chosen isEqualToString:@"Set In"] && chosenAt == 2.996 && change(pose).timing.duration == 0.25);
  // Between keyposes, or before the first, there is no menu.
  [panel showKeyframes:@{@"0:uColor" : keyposes} at:2 frame:1.0 / 60];
  assert(controls[2].state == ICKeyframeStateBetween && controls[2].hasPrevious && controls[2].hasNext);
  assert(!controls[2].diamondMenu());
  [panel showKeyframes:@{@"0:uColor" : keyposes} at:0.5 frame:1.0 / 60];
  assert(!controls[2].diamondMenu());
  [window close];
}

// The Style row's diamond claims a slot for the control at the playhead,
// keyed with the value the panel shows, in one undo step named for it; keyed
// again later, it adds a keypose there.
static void testKeyframeButtonsClaimSlots(void) {
  TextStyleSlotsRegister();
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterLook)] = TextShadowLook;
  host.values[@(TextParameterTemplate)] = @0;
  host.values[@(TextParameterStyleSlots)] = @"";
  host.values[@(TextParameterStyleSlotFirst)] = [KFPose emptyPose];
  host.flags[@(TextParameterStyleSlotFirst)] = @(kFxParameterFlag_CUSTOM_UI | kFxParameterFlag_HIDDEN);
  host.time = CMTimeMake(1, 1);
  TextStyleRow *row = [[TextStyleRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  [row.stylePanel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  [row.stylePanel.keyframeControls[1] pressPart:ICKeyframePartDiamond];
  assert([host.undoName isEqualToString:@"Keyframe Outline Color"] && host.undoDepthAtWrite == 1);
  NSArray<NSArray *> *keyframes = host.keyframes[@(TextParameterStyleSlotFirst)];
  assert([host.values[@(TextParameterStyleSlots)] isEqualToString:@"31=1:uColor"] && keyframes.count == 1);
  KFPose *keyed = keyframes[0][1];
  assert(keyed.values.count == 4 && keyed.values[0].floatValue == 1 && keyed.values[1].floatValue == 0);
  host.time = CMTimeMake(3, 1);
  [row.stylePanel.keyframeControls[1] pressPart:ICKeyframePartDiamond];
  keyframes = host.keyframes[@(TextParameterStyleSlotFirst)];
  assert(keyframes.count == 2 && [keyframes[1][0] doubleValue] == 3 && ((KFPose *)keyframes[1][1]).timing.duration == 0.5);
  // A choice from the keypose's menu rewrites the keypose it was opened for in
  // one undo step named for it and the control, keeping its place.
  SSParameter *color = nil;
  for (TextExposedGroup *group in TextExposedGroups(row.stylePanel.look))
    for (SSParameter *parameter in group.parameters)
      if (group.layerIndex == 1 && [parameter.name isEqualToString:@"uColor"]) color = parameter;
  host.time = CMTimeMake(1, 1);
  row.stylePanel.onKeyposeChoice(1, color, 3, @"Set In", ^KFPose *(KFPose *keypose) {
    return [keypose poseByReplacingTiming:[keypose.timing timingByReplacingDuration:1]];
  });
  keyframes = host.keyframes[@(TextParameterStyleSlotFirst)];
  assert([host.undoName isEqualToString:@"Set In Outline Color"] && host.undoDepthAtWrite == 1);
  assert(keyframes.count == 2 && [keyframes[1][0] doubleValue] == 3 && ((KFPose *)keyframes[1][1]).timing.duration == 1);
  // A strip's move and a menu's delete act on the keypose at its own time,
  // wherever the playhead is.
  row.stylePanel.onMoveKeypose(1, color, 3, 4.5);
  keyframes = host.keyframes[@(TextParameterStyleSlotFirst)];
  assert([host.undoName isEqualToString:@"Move Keyframe Outline Color"] && keyframes.count == 2 && [keyframes[1][0] doubleValue] == 4.5);
  assert(((KFPose *)keyframes[1][1]).timing.duration == 1);
  row.stylePanel.onDeleteKeypose(1, color, 4.5);
  keyframes = host.keyframes[@(TextParameterStyleSlotFirst)];
  assert([host.undoName isEqualToString:@"Delete Keyframe Outline Color"] && keyframes.count == 1);
}

// Size shows the size given; until keyframed, an edit writes Text's Size
// parameter in one undo step named for it; its diamond keys it in its own
// slot, and later edits key the slot, leaving the parameter as it was.
static void testSizeWritesItsParameterUntilKeyframed(void) {
  TextStyleSlotsRegister();
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterLook)] = TextShadowLook;
  host.values[@(TextParameterTemplate)] = @0;
  host.values[@(TextParameterSize)] = @100;
  host.values[@(TextParameterStyleSlots)] = @"";
  host.values[@(TextParameterStyleSlotFirst)] = [KFPose emptyPose];
  host.flags[@(TextParameterStyleSlotFirst)] = @(kFxParameterFlag_CUSTOM_UI | kFxParameterFlag_HIDDEN);
  TextStyleRow *row = [[TextStyleRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  [row.stylePanel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  [row.stylePanel showTextSize:100];
  ICSliderRow *size = (ICSliderRow *)row.stylePanel.rows[0];
  assert([size.titleLabel.stringValue isEqualToString:@"Size"] && size.fields.firstObject.doubleValue == 100);
  size.fields.firstObject.doubleValue = 140;
  size.onValueCommit(size.fields.firstObject);
  assert([host.values[@(TextParameterSize)] doubleValue] == 140 && [host.undoName isEqualToString:@"Size"] && host.undoDepthAtWrite == 1);
  [row.stylePanel showTextSize:140];
  [row.stylePanel.keyframeControls[0] pressPart:ICKeyframePartDiamond];
  assert([host.undoName isEqualToString:@"Keyframe Size"] && [host.values[@(TextParameterStyleSlots)] isEqualToString:@"31=text:uSize"]);
  NSArray<NSArray *> *keyframes = host.keyframes[@(TextParameterStyleSlotFirst)];
  assert(keyframes.count == 1 && [((KFPose *)keyframes[0][1]).values[0] doubleValue] == 140);
  host.time = CMTimeMake(3, 1);
  size.fields.firstObject.doubleValue = 200;
  size.onValueCommit(size.fields.firstObject);
  keyframes = host.keyframes[@(TextParameterStyleSlotFirst)];
  assert(keyframes.count == 2 && [((KFPose *)keyframes[1][1]).values[0] doubleValue] == 200);
  assert([host.values[@(TextParameterSize)] doubleValue] == 140);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    [TextShaderLibrary useDirectory:[NSURL fileURLWithPath:@(getenv("KF_SHADERS"))]];
    testTabsShowOneLayerAtATime();
    testKeyframeControlsReportTheirControl();
    testKeyframeButtonsClaimSlots();
    testSizeWritesItsParameterUntilKeyframed();
    testEditsRewriteTheLook();
  }
  puts("StylePanelTests: a Text tab with Size and a tab for each layer offering controls, values in place, edits written to the look in one undo step, keyframe controls claiming slots, the keypose menu applying choices while open, Size written until keyframed passed");
  return 0;
}
