/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStylePanel_Private.h"

#import "TextStyleSlotValue.h"

// Within this of a keyframe the playhead is on it: under a frame at any rate
// Final Cut Pro plays, more than the rounding in a time read back.
static const double TextStyleKeyframeTolerance = 0.001;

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
  entry.controls = [[ICKeyframeControls alloc]
      initWithFrame:NSMakeRect(width - TextStylePanelInset - ICKeyframeControlsWidth,
                               top + (ICInspectorRowHeight - ICKeyframeControlsHeight) / 2, ICKeyframeControlsWidth,
                               ICKeyframeControlsHeight)];
  __weak TextStylePanel *weakSelf = self;
  entry.controls.onPress = ^(ICKeyframePart part) {
    TextStylePanel *panel = weakSelf;
    if (panel.onKeyframe) panel.onKeyframe(layerIndex, parameter, part);
  };
  // Added after the rows, which reach past the panel's right edge to leave out
  // the inspector's gutters, so the controls take their own clicks.
  [view addSubview:entry.controls];
  // As in the inspector, a control not yet keyframed shows its diamond while
  // the pointer is over its rows.
  [view addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSMakeRect(0, top, width, bottom - top)
                                                     options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways
                                                       owner:self
                                                    userInfo:@{@"keyframes" : @(self.keyframes.count)}]];
  [self.keyframes addObject:entry];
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
  double now = self.playhead;
  for (TextStyleKeyframes *entry in self.keyframes) {
    NSArray<NSNumber *> *times = self.keyframeTimes[entry.key];
    BOOL on = NO, before = NO, after = NO;
    for (NSNumber *time in times) {
      on = on || fabs(time.doubleValue - now) < TextStyleKeyframeTolerance;
      before = before || time.doubleValue < now - TextStyleKeyframeTolerance;
      after = after || time.doubleValue > now + TextStyleKeyframeTolerance;
    }
    entry.controls.state = !times.count ? ICKeyframeStateNone : on ? ICKeyframeStateOn : ICKeyframeStateBetween;
    entry.controls.hasPrevious = before;
    entry.controls.hasNext = after;
  }
}

@end
