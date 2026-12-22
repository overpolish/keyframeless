/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFTimingStrip_Private.h"

#import "KFKeyposeMenu.h"

// The colours of Mirage's timelines: a gap between differing keyposes in its
// warning yellow, the label grey of the inspector for what cannot be edited
// and the playhead, and Final Cut Pro's amber for a keyframe on the playhead.
static NSColor *KFStripWarning(void) {
  return [NSColor colorWithSRGBRed:1 green:0.8 blue:0.008 alpha:1];
}

static NSColor *KFStripAmber(void) {
  return [NSColor colorWithSRGBRed:0.973 green:0.753 blue:0 alpha:1];
}

@implementation KFTimingStrip

- (instancetype)initWithFrame:(NSRect)frame {
  if ((self = [super initWithFrame:frame])) {
    _keyposes = @[];
    _snapTimes = @[];
    _dragIndex = -1;
    _hoverRamp = -1;
  }
  return self;
}

- (BOOL)isFlipped {
  return NO;
}

- (void)setKeyposes:(NSArray<KFKeypose *> *)keyposes {
  _keyposes = [keyposes copy];
  self.needsDisplay = YES;
}

- (void)setPlayhead:(double)playhead {
  if (playhead == _playhead) return;
  _playhead = playhead;
  self.needsDisplay = YES;
}

// The span drawn: the clip, or the keyposes when the clip is not known yet.
- (void)span:(double *)start end:(double *)end {
  *start = self.clipStart;
  *end = self.clipEnd;
  if (*end > *start) return;
  *start = self.keyposes.firstObject.time;
  *end = MAX(self.keyposes.lastObject.time, *start + 1);
}

- (CGFloat)xForTime:(double)seconds {
  double start, end;
  [self span:&start end:&end];
  CGFloat usable = MAX(1, NSWidth(self.bounds) - 2 * KFTimingStripInset);
  return KFTimingStripInset + (CGFloat)((seconds - start) / (end - start)) * usable;
}

- (double)timeForX:(CGFloat)x {
  double start, end;
  [self span:&start end:&end];
  CGFloat usable = MAX(1, NSWidth(self.bounds) - 2 * KFTimingStripInset);
  return start + (x - KFTimingStripInset) / usable * (end - start);
}

- (double)rampStartOf:(NSUInteger)index {
  NSArray<KFKeypose *> *keyposes = self.keyposes;
  if (index >= keyposes.count) return 0;
  double time = keyposes[index].time;
  if (index == 0 || self.control.isSwitch) return time;
  return MAX(time - keyposes[index].pose.timing.duration, keyposes[index - 1].time);
}

- (NSInteger)keyposeAtPoint:(NSPoint)point {
  NSInteger found = -1;
  CGFloat nearest = 6;
  for (NSUInteger i = 0; i < self.keyposes.count; ++i) {
    CGFloat distance = fabs([self xForTime:self.keyposes[i].time] - point.x);
    if (distance <= nearest) {
      nearest = distance;
      found = (NSInteger)i;
    }
  }
  return found;
}

- (NSCursor *)cursorAtPoint:(NSPoint)point {
  if ([self keyposeAtPoint:point] >= 0) return ICKeyframeCursor();
  return [self rampStartAtPoint:point] >= 0 ? ICResizeLeftRightCursor() : nil;
}

- (NSInteger)rampStartAtPoint:(NSPoint)point {
  if (self.control.isSwitch) return -1;
  for (NSUInteger i = 1; i < self.keyposes.count; ++i) {
    double start = [self rampStartOf:i];
    if (start < self.keyposes[i].time && fabs([self xForTime:start] - point.x) <= 4) return (NSInteger)i;
  }
  return -1;
}

// The keyposes in time order with a drag in progress applied.
- (NSArray<KFKeypose *> *)shownKeyposes {
  NSMutableArray<KFKeypose *> *shown = [NSMutableArray array];
  for (NSUInteger i = 0; i < self.keyposes.count; ++i) {
    KFKeypose *keypose = self.keyposes[i];
    if ((NSInteger)i == self.dragIndex && self.dragged) {
      KFPose *pose = keypose.pose;
      if (self.draggingRamp) pose = [pose poseByReplacingTiming:[pose.timing timingByReplacingDuration:keypose.time - self.dragTime]];
      keypose = [KFKeypose keyposeAt:self.draggingRamp ? keypose.time : self.dragTime pose:pose];
    }
    [shown addObject:keypose];
  }
  [shown sortUsingComparator:^NSComparisonResult(KFKeypose *a, KFKeypose *b) {
    return a.time < b.time ? NSOrderedAscending : a.time > b.time ? NSOrderedDescending : NSOrderedSame;
  }];
  return shown;
}

// What the line shows at a time: before the first keypose and after the last
// with no motion there, nothing to edit; a hold, with any motion on it; or a
// transition, from where it starts to its keypose, changing the value.
typedef NS_ENUM(NSInteger, KFStripGap) { KFStripGapFixed, KFStripGapSame, KFStripGapChange };

static KFStripGap KFStripGapAt(NSArray<KFKeypose *> *keyposes, double seconds, BOOL isSwitch) {
  if (seconds < keyposes.firstObject.time) return KFStripGapFixed;
  NSUInteger next = 0;
  while (next < keyposes.count && keyposes[next].time <= seconds) ++next;
  if (next == keyposes.count)
    return !isSwitch && keyposes.lastObject.pose.addedMotion != MTAddedMotionNone ? KFStripGapSame : KFStripGapFixed;
  KFKeypose *from = keyposes[next - 1], *to = keyposes[next];
  double rampStart = MAX(to.time - to.pose.timing.duration, from.time);
  BOOL changing = !isSwitch && seconds >= rampStart && ![from.pose.values isEqualToArray:to.pose.values];
  return changing ? KFStripGapChange : KFStripGapSame;
}

// Grey where nothing is edited; elsewhere the value's own colour, or, as
// Mirage's single lane draws its sections, the warning yellow for a
// transition and the host's accent for a hold.
static NSColor *KFStripColour(KFStripGap gap, NSColor *_Nullable own) {
  if (gap == KFStripGapFixed) return [ICInspectorTokens.labelColor colorWithAlphaComponent:0.5];
  return own ?: gap == KFStripGapChange ? KFStripWarning() : ICInspectorTokens.accentMatchingHost;
}

// Each value's line, sampled at every point across the strip and scaled to
// the values it reaches.
- (void)drawLines:(NSArray<KFKeypose *> *)keyposes {
  KFSlotControl *control = self.control;
  double start, end;
  [self span:&start end:&end];
  KFKeyposeSampler *sampler = control ? [[KFKeyposeSampler alloc] initWithKeyposes:keyposes control:control clipEnd:end] : nil;
  if (!sampler) return;
  NSUInteger components = control.componentCount, drawn = self.componentColors.count ? MIN(self.componentColors.count, components) : components;
  NSInteger columns = MAX(2, (NSInteger)ceil(NSWidth(self.bounds) - 2 * KFTimingStripInset) + 1);
  NSMutableData *samples = [NSMutableData dataWithLength:(NSUInteger)columns * components * sizeof(double)];
  double *value = samples.mutableBytes;
  for (NSInteger i = 0; i < columns; ++i) [sampler sampleAt:[self timeForX:KFTimingStripInset + i] values:value + i * (NSInteger)components];
  CGFloat bottom = 3, top = NSHeight(self.bounds) - 3;
  for (NSUInteger c = 0; c < drawn; ++c) {
    // Scaled to the values the line reaches, not the control's whole range,
    // as a strip is too short for a small move to show against a wide one; a
    // value that never changes lies along the middle.
    double lo = INFINITY, hi = -INFINITY;
    for (NSInteger i = 0; i < columns; ++i) {
      lo = MIN(lo, value[i * (NSInteger)components + (NSInteger)c]);
      hi = MAX(hi, value[i * (NSInteger)components + (NSInteger)c]);
    }
    if (hi - lo < 1e-9) {
      lo -= 1;
      hi += 1;
    }
    NSColor *own = c < self.componentColors.count ? self.componentColors[c] : nil;
    // Runs of one kind of gap stroke together, each starting where the last
    // ended, so the line stays whole.
    KFStripGap runGap = KFStripGapFixed;
    NSBezierPath *run = nil;
    for (NSInteger i = 0; i < columns; ++i) {
      CGFloat x = KFTimingStripInset + i;
      NSPoint point = NSMakePoint(x, bottom + (CGFloat)((value[i * (NSInteger)components + (NSInteger)c] - lo) / (hi - lo)) * (top - bottom));
      KFStripGap gap = KFStripGapAt(keyposes, [self timeForX:x], control.isSwitch);
      if (run && gap == runGap) {
        [run lineToPoint:point];
        continue;
      }
      if (run) {
        [run lineToPoint:point];
        [self strokeLine:run colour:KFStripColour(runGap, own) drawn:drawn];
      }
      run = [NSBezierPath bezierPath];
      [run moveToPoint:point];
      runGap = gap;
    }
    if (run) [self strokeLine:run colour:KFStripColour(runGap, own) drawn:drawn];
  }
}

- (void)strokeLine:(NSBezierPath *)line colour:(NSColor *)colour drawn:(NSUInteger)drawn {
  line.lineWidth = drawn > 1 ? 1.25 : 1.5;
  line.lineJoinStyle = NSLineJoinStyleRound;
  line.lineCapStyle = NSLineCapStyleRound;
  [(drawn > 1 ? [colour colorWithAlphaComponent:colour.alphaComponent * 0.85] : colour) setStroke];
  [line stroke];
}

- (void)drawRect:(NSRect)__unused dirty {
  [[ICInspectorTokens.labelColor colorWithAlphaComponent:0.06] setFill];
  [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:4 yRadius:4] fill];
  NSArray<KFKeypose *> *keyposes = self.shownKeyposes;
  if (keyposes.count) [self drawLines:keyposes];
  // A tick where each move starts, which sets its length when dragged.
  BOOL isSwitch = self.control.isSwitch;
  for (NSUInteger i = 1; i < keyposes.count && !isSwitch; ++i) {
    double rampStart = MAX(keyposes[i].time - keyposes[i].pose.timing.duration, keyposes[i - 1].time);
    if (rampStart >= keyposes[i].time) continue;
    BOOL held = self.dragged && self.draggingRamp && fabs(keyposes[i].time - self.keyposes[(NSUInteger)self.dragIndex].time) < 1e-9;
    BOOL hovered = self.dragIndex < 0 && self.hoverRamp >= 0 && (NSUInteger)self.hoverRamp < self.keyposes.count &&
                   fabs(keyposes[i].time - self.keyposes[(NSUInteger)self.hoverRamp].time) < 1e-9;
    CGFloat x = round([self xForTime:rampStart]) - 0.5;
    // A handle the pointer is over or holds shows as a line across the strip.
    if (held || hovered) {
      [[ICInspectorTokens.labelColor colorWithAlphaComponent:0.35] setFill];
      NSRectFill(NSMakeRect(x, 0, 1, NSHeight(self.bounds)));
    }
    [[ICInspectorTokens.labelColor colorWithAlphaComponent:held || hovered ? 1 : 0.6] setFill];
    NSRectFill(NSMakeRect(x, 0, 1, 5));
  }
  CGFloat playhead = round([self xForTime:self.playhead]) + 0.5;
  [[ICInspectorTokens.labelColor colorWithAlphaComponent:0.85] setFill];
  NSRectFill(NSMakeRect(playhead - 0.5, 0, 1, NSHeight(self.bounds)));
  double half = self.frameDuration > 0 ? self.frameDuration / 2 : 0.001;
  for (NSUInteger i = 0; i < keyposes.count; ++i) {
    KFKeypose *keypose = keyposes[i];
    ICKeyframeEdge arrival, departure;
    KFKeyposeEdges(keypose.pose, i == 0, isSwitch, &arrival, &departure);
    BOOL lit = fabs(keypose.time - self.playhead) < half || (self.dragged && !self.draggingRamp && fabs(keypose.time - self.dragTime) < 1e-9);
    [(lit ? KFStripAmber() : ICInspectorTokens.labelColor) setFill];
    ICKeyframeDrawGlyph(NSMakePoint([self xForTime:keypose.time], NSHeight(self.bounds) / 2), 4.5, arrival, departure, 0);
  }
}

@end
