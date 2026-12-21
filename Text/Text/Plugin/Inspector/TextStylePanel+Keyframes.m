/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStylePanel_Private.h"


@implementation TextStyleKeyframes
@end

@implementation TextStylePanel (Keyframes)

- (void)addKeyframeControlsFor:(SSParameter *)parameter
                         layer:(NSUInteger)layerIndex
                        inView:(NSView *)view
                         width:(CGFloat)width
                           top:(CGFloat)top
                        bottom:(CGFloat)bottom {
  TextStyleKeyframes *entry = [[TextStyleKeyframes alloc] init];
  entry.layerIndex = layerIndex;
  entry.parameter = parameter;
  entry.key = TextStyleControlKey(layerIndex, parameter.name);
  entry.switchControl = TextStyleSlotControl(self.look, layerIndex, parameter).isSwitch;
  entry.controls = [[ICKeyframeControls alloc]
      initWithFrame:NSMakeRect(width - TextStylePanelInset - ICKeyframeControlsWidth,
                               top + (ICInspectorRowHeight - ICKeyframeControlsHeight) / 2, ICKeyframeControlsWidth,
                               ICKeyframeControlsHeight)];
  __weak TextStylePanel *weakSelf = self;
  entry.controls.onPress = ^(ICKeyframePart part) {
    TextStylePanel *panel = weakSelf;
    if (panel.onKeyframe) panel.onKeyframe(layerIndex, parameter, part);
  };
  __weak TextStyleKeyframes *weakEntry = entry;
  entry.controls.diamondMenu = ^NSMenu * {
    TextStyleKeyframes *keyed = weakEntry;
    return keyed ? [weakSelf keyframeMenuFor:keyed] : nil;
  };
  // Added after the rows, which reach past the panel's right edge to leave out
  // the inspector's gutters, so the controls take their own clicks.
  [view addSubview:entry.controls];
  // The diamond shows what a click does while the pointer is over the rows.
  [view addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSMakeRect(0, top, width, bottom - top)
                                                     options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways
                                                       owner:self
                                                    userInfo:@{@"keyframes" : @(self.keyframes.count)}]];
  [self.keyframes addObject:entry];
}

// The index of the control's keypose on the playhead, within half a frame,
// as a keyframe sits on the template's frames stretched over the clip, or
// NSNotFound.
- (NSUInteger)keyposeOn:(TextStyleKeyframes *)entry {
  NSArray<KFKeypose *> *keyposes = self.keyframeLists[entry.key];
  double half = self.frameSeconds > 0 ? self.frameSeconds / 2 : 0.001;
  for (NSUInteger i = 0; i < keyposes.count; ++i)
    if (fabs(keyposes[i].time - self.playhead) < half) return i;
  return NSNotFound;
}

// The diamond's menu on a keypose: Delete Keyframe, then the keypose's In and
// Out (KFKeyposeMenu). A menu's action can come while the menu is still
// tracking, where a host action must not start (docs/host/inspector.md), so
// the work waits for the run loop.
- (nullable NSMenu *)keyframeMenuFor:(TextStyleKeyframes *)entry {
  NSUInteger on = [self keyposeOn:entry];
  if (entry.controls.state != ICKeyframeStateOn || on == NSNotFound) return nil;
  __weak TextStylePanel *weakSelf = self;
  NSUInteger layerIndex = entry.layerIndex;
  SSParameter *parameter = entry.parameter;
  NSMenu *menu = KFKeyposeMenu(self.keyframeLists[entry.key][on].pose, on == 0, entry.isSwitch, ^(NSString *undoName, KFPose *_Nullable (^change)(KFPose *)) {
    dispatch_async(dispatch_get_main_queue(), ^{
      TextStylePanel *panel = weakSelf;
      if (panel.onKeyposeChoice) panel.onKeyposeChoice(layerIndex, parameter, undoName, change);
    });
  });
  NSMenuItem *delete = [[NSMenuItem alloc] initWithTitle:@"Delete Keyframe" action:@selector(deleteKeyframe:) keyEquivalent:@""];
  delete.target = self;
  NSImage *trash = [NSImage imageWithSystemSymbolName:@"trash" accessibilityDescription:nil];
  if (trash) delete.attributedTitle = ICMenuIconTitle(trash, delete.title);
  delete.representedObject = entry;
  [menu insertItem:delete atIndex:0];
  [menu insertItem:NSMenuItem.separatorItem atIndex:1];
  return menu;
}

- (void)deleteKeyframe:(NSMenuItem *)item {
  TextStyleKeyframes *entry = item.representedObject;
  void (^onKeyframe)(NSUInteger, SSParameter *, ICKeyframePart) = self.onKeyframe;
  if (!entry || !onKeyframe) return;
  dispatch_async(dispatch_get_main_queue(), ^{
    onKeyframe(entry.layerIndex, entry.parameter, ICKeyframePartDiamond);
  });
}

- (void)reveal:(NSEvent *)event revealed:(BOOL)revealed {
  NSNumber *index = event.trackingArea.userInfo[@"keyframes"];
  if (index && index.unsignedIntegerValue < self.keyframes.count) self.keyframes[index.unsignedIntegerValue].controls.revealed = revealed;
}

- (void)mouseEntered:(NSEvent *)event {
  [self reveal:event revealed:YES];
}

- (void)mouseExited:(NSEvent *)event {
  [self reveal:event revealed:NO];
}

- (void)showKeyframeStates {
  double now = self.playhead, half = self.frameSeconds > 0 ? self.frameSeconds / 2 : 0.001;
  for (TextStyleKeyframes *entry in self.keyframes) {
    NSArray<KFKeypose *> *keyframes = self.keyframeLists[entry.key];
    NSUInteger on = [self keyposeOn:entry];
    BOOL before = NO, after = NO;
    for (KFKeypose *keyframe in keyframes) {
      before = before || keyframe.time < now - half;
      after = after || keyframe.time > now + half;
    }
    entry.controls.state = !keyframes.count ? ICKeyframeStateNone : on != NSNotFound ? ICKeyframeStateOn : ICKeyframeStateBetween;
    ICKeyframeEdge arrival = ICKeyframeEdgePoint, departure = ICKeyframeEdgePoint;
    if (on != NSNotFound) KFKeyposeEdges(keyframes[on].pose, on == 0, entry.isSwitch, &arrival, &departure);
    entry.controls.arrival = arrival;
    entry.controls.departure = departure;
    entry.controls.hasPrevious = before;
    entry.controls.hasNext = after;
  }
}

@end
