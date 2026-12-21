/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFSlots_Private.h"

static void KFSlotInsert(NSMutableArray<KFSlotEntry *> *entries, KFSlotEntry *entry) {
  NSUInteger index = 0;
  while (index < entries.count && entries[index].seconds < entry.seconds) ++index;
  [entries insertObject:entry atIndex:index];
}

// `entries` without `removed`, as the host has them once it removes that
// keyframe, before any value written in the same action lands.
static NSArray<KFSlotEntry *> *KFSlotWithout(NSArray<KFSlotEntry *> *entries, KFSlotEntry *removed) {
  NSMutableArray<KFSlotEntry *> *left = [entries mutableCopy];
  for (NSUInteger i = 0; i < left.count; ++i)
    if (left[i].pose.role == removed.pose.role && left[i].pose.identifier == removed.pose.identifier &&
        fabs(left[i].seconds - removed.seconds) < 1e-6) {
      [left removeObjectAtIndex:i];
      break;
    }
  return left;
}

// Where the transition into `keypose` begins, after `previous`: `duration`
// before it, unless that is not after the keypose before, where the
// transition takes the whole gap and has no start of its own.
static KFSlotEntry *KFSlotWantedStart(id<PROAPIAccessing> manager, KFSlotEntry *previous, KFSlotEntry *keypose) {
  double duration = keypose.pose.timing.duration, start = keypose.seconds - duration;
  if (duration <= 0 || start <= previous.seconds || KFSlotSameTime(manager, start, previous.seconds)) return nil;
  CMTime at = CMTimeSubtract(keypose.time, CMTimeMakeWithSeconds(duration, MAX(keypose.time.timescale, 600)));
  return [KFSlotEntry entryAt:at pose:[KFPose startOf:keypose.pose holding:previous.pose.values]];
}

// A start kept within half a frame of its place, as the host may put a
// keyframe on the nearest of the Motion template's frames: moving it again
// would never settle.
NSArray<KFSlotEntry *> *KFSlotPlaceStarts(id<PROAPIAccessing> manager, UInt32 slot, NSArray<KFSlotEntry *> *entries,
                                          NSMutableArray<NSArray<KFSlotEntry *> *> *trail) {
  id<FxKeyframeAPI_v3> keyframes = [manager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  NSMutableDictionary<NSNumber *, KFSlotEntry *> *wanted = [NSMutableDictionary dictionary];
  KFSlotEntry *previous = nil;
  for (KFSlotEntry *entry in entries) {
    if (entry.pose.role != KFPoseRoleKeypose || entry.pose.empty) continue;
    KFSlotEntry *start = previous ? KFSlotWantedStart(manager, previous, entry) : nil;
    if (start) wanted[@(entry.pose.identifier)] = start;
    previous = entry;
  }
  NSMutableArray<KFSlotEntry *> *after = [entries mutableCopy];
  NSMutableSet<NSNumber *> *kept = [NSMutableSet set];
  for (NSInteger i = (NSInteger)after.count - 1; i >= 0; --i) {
    KFSlotEntry *entry = after[(NSUInteger)i];
    if (entry.pose && entry.pose.role != KFPoseRoleStart) continue;
    NSNumber *identifier = @(entry.pose.identifier);
    KFSlotEntry *want = entry.pose ? wanted[identifier] : nil;
    if (want && ![kept containsObject:identifier] && KFSlotSameTime(manager, want.seconds, entry.seconds)) {
      [kept addObject:identifier];
      if ([entry.pose.values isEqualToArray:want.pose.values]) continue;
      if (![set setCustomParameterValue:want.pose toParameter:slot atTime:entry.time]) return nil;
      after[(NSUInteger)i] = [KFSlotEntry entryAt:entry.time pose:want.pose];
      continue;
    }
    if (!entry.pose) continue;
    if ([keyframes removeKeyframeAtIndex:(NSUInteger)i fromParameter:slot andChannel:0]) return nil;
    [after removeObjectAtIndex:(NSUInteger)i];
    [trail addObject:KFSlotWithout(trail.lastObject, entry)];
  }
  for (NSNumber *identifier in wanted) {
    if ([kept containsObject:identifier]) continue;
    KFSlotEntry *want = wanted[identifier];
    if (![set setCustomParameterValue:want.pose toParameter:slot atTime:want.time]) return nil;
    KFSlotInsert(after, want);
  }
  return after;
}

static KFPose *KFSlotNewKeypose(KFSlotControl *control, NSArray<NSNumber *> *values) {
  KFPose *pose = [KFPose keyposeWithValues:values];
  return control.isSwitch ? [pose poseByReplacingTiming:[pose.timing timingByReplacingDuration:0]] : pose;
}

// Claims a free slot for `control`: named for it and shown before anything is
// written, the order in which showing a slot was seen to work; written after
// the slot list, it stayed hidden. The slot takes the keypose as its
// constant, which the first keyframe, added at the time, then holds.
static UInt32 KFSlotClaim(id<PROAPIAccessing> manager, CMTime time, KFSlotControl *control, NSArray<NSNumber *> *values) {
  KFSlotTable *table = KFSlotTableRegistered();
  NSMutableDictionary<NSNumber *, NSString *> *claimed = [KFSlotsClaimed(manager) mutableCopy];
  UInt32 slot = 0;
  for (NSUInteger candidate = table.firstSlot; !slot && [table containsSlot:candidate]; ++candidate)
    if (!claimed[@(candidate)]) slot = (UInt32)candidate;
  if (!slot) return 0;
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  id<FxDynamicParameterAPI_v3> dynamic = [manager apiForProtocol:@protocol(FxDynamicParameterAPI_v3)];
  id<FxKeyframeAPI_v3> keyframes = [manager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  [dynamic setParameter:slot name:control.name];
  KFSlotShow(manager, slot, YES);
  KFPose *pose = KFSlotNewKeypose(control, values);
  if (![set setCustomParameterValue:pose toParameter:slot atTime:time]) return 0;
  FxKeyframe keyframe;
  FxInitKeyframe(keyframe, kFxKeyframe_CurrentVersion);
  keyframe.time = time;
  if ([keyframes addKeyframe:&keyframe toParameter:slot andChannel:0]) return 0;
  claimed[@(slot)] = control.key;
  if (!KFSlotsList(manager, claimed)) return 0;
  KFSlotNoteWritten(manager, slot, @[ @[], @[ [KFSlotEntry entryAt:time pose:pose] ] ]);
  return slot;
}

// A value on a keypose is written at the keypose's own time, as listed, so the
// host changes it rather than adding one beside it; on a start, the start
// becomes a keypose there.
UInt32 KFSlotKey(id<PROAPIAccessing> manager, CMTime time, KFSlotControl *control, NSArray<NSNumber *> *values) {
  UInt32 slot = KFSlotHolding(manager, control.key);
  if (!slot) return KFSlotClaim(manager, time, control, values);
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  NSArray<KFSlotEntry *> *listed = KFSlotListed(manager, slot);
  NSUInteger on = listed ? KFSlotEntryAt(manager, listed, time) : NSNotFound;
  KFPose *existing = on != NSNotFound ? listed[on].pose : nil;
  CMTime at = on != NSNotFound ? listed[on].time : time;
  KFPose *pose = existing.role == KFPoseRoleKeypose && existing && !existing.empty ? [existing poseByReplacingValues:values]
                                                                                    : KFSlotNewKeypose(control, values);
  if (![set setCustomParameterValue:pose toParameter:slot atTime:at]) return 0;
  // Before the renderer has listed the slot its starts cannot be placed; the
  // next edit after it has places them.
  if (!listed) return slot;
  NSMutableArray<KFSlotEntry *> *entries = [listed mutableCopy];
  KFSlotEntry *entry = [KFSlotEntry entryAt:at pose:pose];
  if (on != NSNotFound) entries[on] = entry;
  else KFSlotInsert(entries, entry);
  NSMutableArray<NSArray<KFSlotEntry *> *> *trail = [NSMutableArray arrayWithObject:listed];
  NSArray<KFSlotEntry *> *placed = KFSlotPlaceStarts(manager, slot, entries, trail);
  [trail addObject:placed ?: entries];
  KFSlotNoteWritten(manager, slot, trail);
  return placed ? slot : 0;
}

BOOL KFSlotDeleteKeypose(id<PROAPIAccessing> manager, CMTime time, NSString *key) {
  UInt32 slot = KFSlotHolding(manager, key);
  NSArray<KFSlotEntry *> *listed = slot ? KFSlotListed(manager, slot) : nil;
  NSUInteger index = listed ? KFSlotEntryAt(manager, listed, time) : NSNotFound;
  if (index == NSNotFound || listed[index].pose.role != KFPoseRoleKeypose) return NO;
  id<FxKeyframeAPI_v3> keyframes = [manager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  if ([keyframes removeKeyframeAtIndex:index fromParameter:slot andChannel:0]) return NO;
  NSMutableArray<KFSlotEntry *> *entries = [listed mutableCopy];
  [entries removeObjectAtIndex:index];
  NSMutableArray<NSArray<KFSlotEntry *> *> *trail = [NSMutableArray arrayWithObjects:listed, [entries copy], nil];
  NSArray<KFSlotEntry *> *placed = KFSlotPlaceStarts(manager, slot, entries, trail);
  [trail addObject:placed ?: entries];
  KFSlotNoteWritten(manager, slot, trail);
  return YES;
}
