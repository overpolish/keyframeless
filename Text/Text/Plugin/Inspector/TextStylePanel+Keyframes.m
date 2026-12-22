/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStylePanel_Private.h"

#import <QuartzCore/QuartzCore.h>

@implementation TextStyleKeyframes
@end

// The space a strip takes under its control's rows.
static const CGFloat TextStyleStripGap = 2, TextStyleStripSpace = KFTimingStripHeight + 6;

@implementation TextStylePanel (Keyframes)

- (void)addControl:(SSParameter *)parameter layer:(NSUInteger)layerIndex rows:(NSArray<NSView *> *)rows inView:(TextStyleGroupView *)view {
  TextStyleKeyframes *entry = [[TextStyleKeyframes alloc] init];
  entry.layerIndex = layerIndex;
  entry.parameter = parameter;
  entry.key = TextStyleControlKey(layerIndex, parameter.name);
  entry.switchControl = TextStyleSlotControl(self.look, layerIndex, parameter).isSwitch;
  entry.rows = rows;
  for (NSView *row in rows) [view addSubview:row];
  entry.controls = [[ICKeyframeControls alloc] initWithFrame:NSMakeRect(0, 0, ICKeyframeControlsWidth, ICKeyframeControlsHeight)];
  __weak TextStylePanel *weakSelf = self;
  __weak TextStyleKeyframes *weakEntry = entry;
  entry.controls.onPress = ^(ICKeyframePart part) {
    TextStylePanel *panel = weakSelf;
    if (panel.onKeyframe) panel.onKeyframe(layerIndex, parameter, part);
  };
  entry.controls.diamondMenu = ^NSMenu * {
    TextStylePanel *panel = weakSelf;
    TextStyleKeyframes *keyed = weakEntry;
    NSUInteger on = keyed ? [panel keyposeOn:keyed] : NSNotFound;
    return keyed.controls.state == ICKeyframeStateOn && on != NSNotFound ? [panel keyposeMenuFor:keyed at:on] : nil;
  };
  // Added after the rows, which reach past the panel's right edge to leave out
  // the inspector's gutters, so the controls take their own clicks.
  [view addSubview:entry.controls];
  entry.strip = [[KFTimingStrip alloc] initWithFrame:NSZeroRect];
  entry.strip.hidden = YES;
  entry.strip.control = TextStyleSlotControl(self.look, layerIndex, parameter);
  // A colour's red, green and blue draw in their own colours, its alpha not
  // at all, as Mirage's timelines draw a colour.
  if (parameter.kind == SSParameterColor)
    entry.strip.componentColors = @[
      [NSColor colorWithSRGBRed:0.95 green:0.35 blue:0.35 alpha:1], [NSColor colorWithSRGBRed:0.4 green:0.85 blue:0.45 alpha:1],
      [NSColor colorWithSRGBRed:0.45 green:0.6 blue:0.95 alpha:1]
    ];
  entry.strip.onSeek = ^(double seconds) {
    TextStylePanel *panel = weakSelf;
    if (panel.onSeek) panel.onSeek(seconds);
  };
  entry.strip.onMove = ^(double from, double to) {
    TextStylePanel *panel = weakSelf;
    if (panel.onMoveKeypose) panel.onMoveKeypose(layerIndex, parameter, from, to);
  };
  entry.strip.onLength = ^(double keypose, double seconds) {
    TextStylePanel *panel = weakSelf;
    if (panel.onKeyposeChoice)
      panel.onKeyposeChoice(layerIndex, parameter, keypose, @"Set In", ^KFPose *(KFPose *pose) {
        return [pose poseByReplacingTiming:[pose.timing timingByReplacingDuration:seconds]];
      });
  };
  entry.strip.keyposeMenu = ^NSMenu *(NSUInteger index) {
    TextStyleKeyframes *keyed = weakEntry;
    return keyed ? [weakSelf keyposeMenuFor:keyed at:index] : nil;
  };
  [view addSubview:entry.strip];
  [view.entries addObject:entry];
  [self.keyframes addObject:entry];
}

- (void)stackGroup:(TextStyleGroupView *)view animated:(BOOL)animated {
  animated = animated && view.window && !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
  [NSAnimationContext beginGrouping];
  NSAnimationContext.currentContext.duration = animated ? ICFloatingPanelResize : 0;
  NSAnimationContext.currentContext.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
  void (^place)(NSView *, NSRect) = ^(NSView *placed, NSRect frame) {
    if (animated) placed.animator.frame = frame;
    else placed.frame = frame;
  };
  CGFloat width = NSWidth(view.frame), y = view.top;
  for (TextStyleKeyframes *entry in view.entries) {
    CGFloat top = y;
    for (NSView *row in entry.rows) {
      place(row, TextStyleRowFrame(width, view.inset, y));
      y += ICInspectorRowHeight;
    }
    place(entry.controls, NSMakeRect(width - TextStylePanelInset - ICKeyframeControlsWidth, top + (ICInspectorRowHeight - ICKeyframeControlsHeight) / 2,
                                     ICKeyframeControlsWidth, ICKeyframeControlsHeight));
    if (!entry.strip.hidden) {
      // A strip appearing takes its place at once and fades in there.
      BOOL appearing = NSIsEmptyRect(entry.strip.frame) || entry.strip.alphaValue == 0;
      NSRect frame = NSMakeRect(view.inset, y + TextStyleStripGap, width - view.inset - TextStylePanelInset, KFTimingStripHeight);
      if (appearing && animated) {
        entry.strip.frame = frame;
        entry.strip.animator.alphaValue = 1;
      } else {
        place(entry.strip, frame);
        entry.strip.alphaValue = 1;
      }
      y += TextStyleStripSpace;
    }
    // The diamond shows what a click does while the pointer is over the rows.
    if (entry.trackingArea) [view removeTrackingArea:entry.trackingArea];
    entry.trackingArea = [[NSTrackingArea alloc] initWithRect:NSMakeRect(0, top, width, y - top)
                                                      options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways
                                                        owner:self
                                                     userInfo:@{@"keyframes" : @([self.keyframes indexOfObject:entry])}];
    [view addTrackingArea:entry.trackingArea];
  }
  [NSAnimationContext endGrouping];
  view.frame = NSMakeRect(NSMinX(view.frame), NSMinY(view.frame), width, y + TextStylePanelMargin);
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

// A keypose's menu, from its diamond or its strip: Delete Keyframe, then its
// In and Out (KFKeyposeMenu), each acting on that keypose at its own time.
// A menu's action comes while the menu is still tracking, where a host action
// must not start (docs/host/inspector.md), so the work goes to the main queue,
// which runs while the In and Out choices keep the menu open.
- (nullable NSMenu *)keyposeMenuFor:(TextStyleKeyframes *)entry at:(NSUInteger)index {
  NSArray<KFKeypose *> *keyposes = self.keyframeLists[entry.key];
  if (index >= keyposes.count) return nil;
  double seconds = keyposes[index].time;
  __weak TextStylePanel *weakSelf = self;
  NSUInteger layerIndex = entry.layerIndex;
  SSParameter *parameter = entry.parameter;
  NSMenu *menu = KFKeyposeMenu(keyposes[index].pose, index == 0, entry.isSwitch, ^(NSString *undoName, KFPose *_Nullable (^change)(KFPose *)) {
    dispatch_async(dispatch_get_main_queue(), ^{
      TextStylePanel *panel = weakSelf;
      if (panel.onKeyposeChoice) panel.onKeyposeChoice(layerIndex, parameter, seconds, undoName, change);
    });
  });
  NSMenuItem *delete = [[NSMenuItem alloc] initWithTitle:@"Delete Keyframe" action:@selector(deleteKeyframe:) keyEquivalent:@""];
  delete.target = self;
  NSImage *trash = [NSImage imageWithSystemSymbolName:@"trash" accessibilityDescription:nil];
  if (trash) delete.attributedTitle = ICMenuIconTitle(trash, delete.title);
  delete.representedObject = @[ entry, @(seconds) ];
  [menu insertItem:delete atIndex:0];
  [menu insertItem:NSMenuItem.separatorItem atIndex:1];
  return menu;
}

- (void)deleteKeyframe:(NSMenuItem *)item {
  NSArray *target = item.representedObject;
  TextStyleKeyframes *entry = target.firstObject;
  double seconds = [target.lastObject doubleValue];
  __weak TextStylePanel *weakSelf = self;
  dispatch_async(dispatch_get_main_queue(), ^{
    TextStylePanel *panel = weakSelf;
    if (panel.onDeleteKeypose) panel.onDeleteKeypose(entry.layerIndex, entry.parameter, seconds);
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

// Every keypose and ramp start on any strip, which a Command-drag snaps to.
- (NSArray<NSNumber *> *)snapTimes {
  NSMutableArray<NSNumber *> *times = [NSMutableArray array];
  for (TextStyleKeyframes *entry in self.keyframes)
    for (NSUInteger i = 0; i < entry.strip.keyposes.count; ++i) {
      [times addObject:@(entry.strip.keyposes[i].time)];
      if (i > 0) [times addObject:@([entry.strip rampStartOf:i])];
    }
  return times;
}

- (void)showKeyframeStates {
  double now = self.playhead, half = self.frameSeconds > 0 ? self.frameSeconds / 2 : 0.001;
  NSMutableSet<TextStyleGroupView *> *restack = [NSMutableSet set];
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
    KFTimingStrip *strip = entry.strip;
    strip.keyposes = keyframes ?: @[];
    strip.clipStart = self.clipStart;
    strip.clipEnd = self.clipEnd;
    strip.frameDuration = self.frameSeconds;
    strip.playhead = now;
    strip.needsDisplay = YES;
    if (strip.hidden != !keyframes.count) {
      strip.hidden = !keyframes.count;
      // A strip about to appear starts clear, to fade in once placed.
      if (!strip.hidden) strip.alphaValue = 0;
      [restack addObject:(TextStyleGroupView *)strip.superview];
    }
  }
  NSArray<NSNumber *> *snapTimes = self.snapTimes;
  for (TextStyleKeyframes *entry in self.keyframes) entry.strip.snapTimes = snapTimes;
  if (!restack.count) return;
  for (TextStyleGroupView *view in restack) [self stackGroup:view animated:YES];
  [self reportSizeAnimated:YES];
}

@end
