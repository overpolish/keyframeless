/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyleRow_Private.h"

#import "TextExposure.h"
#import "TextStylePanel.h"
#import "TextStyleSlots.h"

@implementation TextStyleRow (Keyframes)

// A control's name as its slot and undo step show it.
- (NSString *)nameOf:(SSParameter *)parameter layer:(NSUInteger)layerIndex {
  return TextStyleSlotControl(self.stylePanel.look, layerIndex, parameter).name;
}

// On a keyframe the diamond deletes it; otherwise it keys the control at the
// playhead with the value it shows there, claiming a slot if it has none.
- (void)keyframe:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex {
  id<PROAPIAccessing> manager = self.apiManager;
  TextLook *shown = self.stylePanel.look;
  if (!manager || (layerIndex != TextStyleTextGroup && layerIndex >= shown.layers.count)) return;
  KFSlotControl *control = TextStyleSlotControl(shown, layerIndex, parameter);
  NSArray<NSNumber *> *values = TextStyleSlotValues(control, [self.stylePanel valueOfParameter:parameter layer:layerIndex]);
  BOOL on = [self controlsFor:control.key].state == ICKeyframeStateOn;
  KFHostEdit(manager, self, [(on ? @"Delete Keyframe " : @"Keyframe ") stringByAppendingString:control.name], ^BOOL(CMTime time) {
    return on ? KFSlotDeleteKeypose(manager, time, control.key) : KFSlotKey(manager, time, control, values) != 0;
  });
  [self.clock refreshNow];
}

// A time in seconds as the host's action time is given, at least as fine as
// 1/60000 s, so a keypose between the host's ticks keeps its place.
static CMTime TextAt(double seconds, CMTime like) {
  return CMTimeMakeWithSeconds(seconds, MAX(like.timescale, 60000));
}

- (void)keyposeEdit:(NSString *)undoName
             ofLayer:(NSUInteger)layerIndex
           parameter:(SSParameter *)parameter
                  do:(BOOL (^)(id<PROAPIAccessing> manager, CMTime time, NSString *key))body {
  id<PROAPIAccessing> manager = self.apiManager;
  TextLook *shown = self.stylePanel.look;
  if (!manager || (layerIndex != TextStyleTextGroup && layerIndex >= shown.layers.count)) return;
  KFSlotControl *control = TextStyleSlotControl(shown, layerIndex, parameter);
  KFHostEdit(manager, self, [NSString stringWithFormat:@"%@ %@", undoName, control.name], ^BOOL(CMTime time) {
    return body(manager, time, control.key);
  });
  [self.clock refreshNow];
}

- (void)changeKeyposeOf:(SSParameter *)parameter
                ofLayer:(NSUInteger)layerIndex
                     at:(double)seconds
                  named:(NSString *)undoName
                 change:(KFPose *_Nullable (^)(KFPose *keypose))change {
  [self keyposeEdit:undoName ofLayer:layerIndex parameter:parameter do:^BOOL(id<PROAPIAccessing> manager, CMTime time, NSString *key) {
    return KFSlotChangeKeypose(manager, TextAt(seconds, time), key, change);
  }];
}

- (void)deleteKeyposeOf:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex at:(double)seconds {
  [self keyposeEdit:@"Delete Keyframe" ofLayer:layerIndex parameter:parameter do:^BOOL(id<PROAPIAccessing> manager, CMTime time, NSString *key) {
    return KFSlotDeleteKeypose(manager, TextAt(seconds, time), key);
  }];
}

- (void)moveKeyposeOf:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex from:(double)from to:(double)to {
  [self keyposeEdit:@"Move Keyframe" ofLayer:layerIndex parameter:parameter do:^BOOL(id<PROAPIAccessing> manager, CMTime time, NSString *key) {
    return KFSlotMoveKeypose(manager, TextAt(from, time), TextAt(to, time), key);
  }];
}

- (ICKeyframeControls *)controlsFor:(NSString *)key {
  NSArray<ICKeyframeControls *> *all = self.stylePanel.keyframeControls;
  NSUInteger index = 0;
  for (TextExposedGroup *group in TextStyleGroups(self.stylePanel.look))
    for (SSParameter *parameter in group.parameters) {
      if ([TextStyleControlKey(group.layerIndex, parameter.name) isEqualToString:key]) return index < all.count ? all[index] : nil;
      ++index;
    }
  return nil;
}

// The playhead and the control's nearest keyframe that way, and a frame.
typedef struct {
  double now, target, frame;
} TextKeyframeStep;

- (TextKeyframeStep)stepToward:(BOOL)forward keyframeOf:(NSString *)key {
  id<PROAPIAccessing> manager = self.apiManager;
  __block TextKeyframeStep step = {0, NAN, 0};
  if (!manager) return step;
  KFInHostAction(manager, self, ^BOOL(CMTime time) {
    step.now = CMTimeGetSeconds(time);
    step.frame = KFSlotsFrame(manager);
    for (KFKeypose *keyframe in KFSlotsKeyposes(manager)[key]) {
      double t = keyframe.time, half = step.frame / 2;
      if (forward ? t > step.now + half && !(t >= step.target) : t < step.now - half && !(t <= step.target)) step.target = t;
    }
    return YES;
  });
  return step;
}

// Moves the playhead to the control's nearest keyframe that way, on the
// clip's frame nearest it, as the template's frames under a keyframe seldom
// fall on the clip's. Keyframe and action times are on the clip's media clock,
// and `movePlayheadToTime:` takes the project's timeline clock, which only
// `timelineTime:fromInputTime:` converts to (Keyframeless X's README in the
// archive, "The clock"). Its result is ignored: the host reports a move it
// makes as refused for some clips.
- (void)step:(BOOL)forward toKeyframeOf:(NSString *)key {
  TextKeyframeStep step = [self stepToward:forward keyframeOf:key];
  id<PROAPIAccessing> manager = self.apiManager;
  if (isnan(step.target) || step.frame <= 0 || !manager) return;
  [self seekTo:step.now + llround((step.target - step.now) / step.frame) * step.frame];
}

- (void)seekTo:(double)seconds {
  id<PROAPIAccessing> manager = self.apiManager;
  if (!manager) return;
  KFInHostAction(manager, self, ^BOOL(CMTime time) {
    id<FxTimingAPI_v4> timing = [manager apiForProtocol:@protocol(FxTimingAPI_v4)];
    id<FxCommandAPI_v2> commands = [manager apiForProtocol:@protocol(FxCommandAPI_v2)];
    CMTime timeline = kCMTimeInvalid;
    [timing timelineTime:&timeline fromInputTime:TextAt(seconds, time)];
    if (!CMTIME_IS_NUMERIC(timeline)) return NO;
    [commands movePlayheadToTime:timeline error:NULL];
    return YES;
  });
  [self.clock refreshNow];
}

// A claimed slot whose keyframes the user removed is freed. The slots' rows
// are zero points tall and may never refresh, so the Style row, always
// present, looks for them.
- (void)releaseEmptySlots {
  if (self.releasing) return;
  NSMutableArray<NSNumber *> *empty = [NSMutableArray array];
  for (NSNumber *slot in KFSlotsClaimed(self.apiManager))
    if (KFSlotLostKeyframes(self.apiManager, slot.unsignedIntValue)) [empty addObject:slot];
  if (!empty.count) return;
  self.releasing = YES;
  __weak TextStyleRow *weakSelf = self;
  [self later:^(id<PROAPIAccessing> manager, CMTime time) {
    for (NSNumber *slot in empty) KFSlotRelease(manager, time, slot.unsignedIntValue);
    TextStyleRow *row = weakSelf;
    row.releasing = NO;
  }];
}

@end
