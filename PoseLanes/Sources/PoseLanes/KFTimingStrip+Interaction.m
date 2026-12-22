/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFTimingStrip_Private.h"

@import InspectorControls;

// How far the pointer travels before a press on a keypose becomes a move, and
// how near a Command-drag must come to a time to snap to it, in points.
static const CGFloat KFTimingStripDragDistance = 3, KFTimingStripSnapDistance = 6;

@implementation KFTimingStrip (Interaction)

// The panel the strip sits in takes clicks without becoming key
// (ICFloatingPanel), so a click acts at once.
- (BOOL)acceptsFirstMouse:(NSEvent *)__unused event {
  return YES;
}

- (NSPoint)pointOf:(NSEvent *)event {
  return [self convertPoint:event.locationInWindow fromView:nil];
}

// The times a Command-drag snaps to: the playhead, the owner's, and this
// lane's keyposes and ramp starts, less the one being dragged.
- (NSArray<NSNumber *> *)snapCandidatesExcluding:(NSInteger)index {
  NSMutableArray<NSNumber *> *times = [NSMutableArray arrayWithObject:@(self.playhead)];
  [times addObjectsFromArray:self.snapTimes];
  for (NSUInteger i = 0; i < self.keyposes.count; ++i) {
    if ((NSInteger)i == index) continue;
    [times addObject:@(self.keyposes[i].time)];
    if (i > 0) [times addObject:@([self rampStartOf:i])];
  }
  return times;
}

// `seconds` kept to the clip and put on a frame, or with Command held, on the
// nearest snap time within reach.
- (double)place:(double)seconds modifiers:(NSEventModifierFlags)modifiers excluding:(NSInteger)index {
  double start = self.clipStart, end = self.clipEnd > self.clipStart ? self.clipEnd : INFINITY;
  seconds = MAX(start, MIN(end, seconds));
  if (modifiers & NSEventModifierFlagCommand) {
    CGFloat x = [self xForTime:seconds], nearest = KFTimingStripSnapDistance;
    double snapped = NAN;
    for (NSNumber *time in [self snapCandidatesExcluding:index]) {
      CGFloat distance = fabs([self xForTime:time.doubleValue] - x);
      if (distance <= nearest) {
        nearest = distance;
        snapped = time.doubleValue;
      }
    }
    if (!isnan(snapped)) return snapped;
  }
  if (self.frameDuration > 0) seconds = start + round((seconds - start) / self.frameDuration) * self.frameDuration;
  return MAX(start, MIN(end, seconds));
}

- (void)seekTo:(double)seconds {
  if (self.onSeek) self.onSeek(seconds);
}

// Tracked while the panel is not key, as it seldom is, the host keeping the
// keyboard.
- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  for (NSTrackingArea *area in self.trackingAreas)
    if (area.owner == self) [self removeTrackingArea:area];
  NSTrackingAreaOptions options = NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingCursorUpdate | NSTrackingActiveAlways |
                                  NSTrackingInVisibleRect;
  [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:options owner:self userInfo:nil]];
}

// Lights the ramp start under `point` and shows its cursor; a press in
// progress keeps what it took.
- (void)hoverAt:(NSPoint)point {
  if (self.dragIndex >= 0 || self.scrubbing) return;
  NSInteger ramp = [self keyposeAtPoint:point] < 0 ? [self rampStartAtPoint:point] : -1;
  if (ramp != self.hoverRamp) {
    self.hoverRamp = ramp;
    self.needsDisplay = YES;
  }
  [[self cursorAtPoint:point] ?: NSCursor.arrowCursor set];
}

- (void)mouseMoved:(NSEvent *)event {
  [self hoverAt:[self pointOf:event]];
}

- (void)mouseEntered:(NSEvent *)event {
  [self hoverAt:[self pointOf:event]];
}

- (void)cursorUpdate:(NSEvent *)event {
  [self hoverAt:[self pointOf:event]];
}

- (void)mouseExited:(NSEvent *)__unused event {
  if (self.dragIndex >= 0 || self.scrubbing) return;
  if (self.hoverRamp >= 0) self.needsDisplay = YES;
  self.hoverRamp = -1;
  [NSCursor.arrowCursor set];
}

- (void)mouseDown:(NSEvent *)event {
  if ((event.modifierFlags & NSEventModifierFlagControl) && [self openMenuFor:event]) return;
  NSPoint point = [self pointOf:event];
  self.pressPoint = point;
  self.dragged = NO;
  self.dragIndex = [self keyposeAtPoint:point];
  self.draggingRamp = NO;
  self.scrubbing = NO;
  if (self.dragIndex < 0) {
    self.dragIndex = [self rampStartAtPoint:point];
    self.draggingRamp = self.dragIndex >= 0;
  }
  if (self.dragIndex >= 0) return;
  self.scrubbing = YES;
  self.dragTime = [self place:[self timeForX:point.x] modifiers:event.modifierFlags excluding:-1];
  [self seekTo:self.dragTime];
}

- (void)mouseDragged:(NSEvent *)event {
  NSPoint point = [self pointOf:event];
  double time = [self place:[self timeForX:point.x] modifiers:event.modifierFlags excluding:self.dragIndex];
  if (self.scrubbing) {
    if (time != self.dragTime) [self seekTo:time];
    self.dragTime = time;
    return;
  }
  if (self.dragIndex < 0) return;
  if (!self.dragged && fabs(point.x - self.pressPoint.x) < KFTimingStripDragDistance) return;
  self.dragged = YES;
  [(self.draggingRamp ? ICResizeLeftRightCursor() : ICKeyframeCursor()) set];
  // A ramp starts no later than its keypose and no earlier than the clip.
  self.dragTime = self.draggingRamp ? MIN(time, self.keyposes[(NSUInteger)self.dragIndex].time) : time;
  self.needsDisplay = YES;
}

- (void)mouseUp:(NSEvent *)event {
  NSInteger index = self.dragIndex;
  BOOL dragged = self.dragged, ramp = self.draggingRamp;
  double time = self.dragTime;
  self.dragIndex = -1;
  self.dragged = NO;
  self.scrubbing = NO;
  self.needsDisplay = YES;
  [self hoverAt:[self pointOf:event]];
  if (index < 0 || index >= (NSInteger)self.keyposes.count) return;
  double keypose = self.keyposes[(NSUInteger)index].time;
  if (!dragged) {
    if (!ramp) [self seekTo:keypose];
  } else if (ramp) {
    double length = keypose - time;
    if (self.onLength && fabs(length - self.keyposes[(NSUInteger)index].pose.timing.duration) > 1e-9) self.onLength(keypose, length);
  } else if (self.onMove && fabs(time - keypose) > 1e-9) {
    self.onMove(keypose, time);
  }
}

- (BOOL)openMenuFor:(NSEvent *)event {
  NSPoint point = [self pointOf:event];
  NSInteger index = [self keyposeAtPoint:point];
  NSMenu *menu = index >= 0 && self.keyposeMenu ? self.keyposeMenu((NSUInteger)index) : nil;
  if (!menu) return NO;
  [menu popUpMenuPositioningItem:nil atLocation:point inView:self];
  return YES;
}

- (void)rightMouseDown:(NSEvent *)event {
  if (![self openMenuFor:event]) [super rightMouseDown:event];
}

@end
