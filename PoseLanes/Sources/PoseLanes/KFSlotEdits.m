/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFSlots_Private.h"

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
  KFSlotNoteWritten(manager, slot, @[ [KFSlotEntry entryAt:time pose:pose] ]);
  return slot;
}

// A value on a keypose is written at the keypose's own time, as listed, so the
// host changes it rather than adding one beside it; elsewhere, written at a
// time on a keyframed parameter, it adds a keyframe there.
UInt32 KFSlotKey(id<PROAPIAccessing> manager, CMTime time, KFSlotControl *control, NSArray<NSNumber *> *values) {
  UInt32 slot = KFSlotHolding(manager, control.key);
  if (!slot) return KFSlotClaim(manager, time, control, values);
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  NSArray<KFSlotEntry *> *listed = KFSlotListed(manager, slot);
  NSUInteger on = listed ? KFSlotEntryAt(manager, listed, time) : NSNotFound;
  KFPose *existing = on != NSNotFound ? listed[on].pose : nil;
  CMTime at = on != NSNotFound ? listed[on].time : time;
  KFPose *pose = existing && !existing.empty ? [existing poseByReplacingValues:values] : KFSlotNewKeypose(control, values);
  if (![set setCustomParameterValue:pose toParameter:slot atTime:at]) return 0;
  if (!listed) return slot;
  NSMutableArray<KFSlotEntry *> *entries = [listed mutableCopy];
  KFSlotEntry *entry = [KFSlotEntry entryAt:at pose:pose];
  if (on != NSNotFound) {
    entries[on] = entry;
  } else {
    NSUInteger index = 0;
    while (index < entries.count && entries[index].seconds < entry.seconds) ++index;
    [entries insertObject:entry atIndex:index];
  }
  KFSlotNoteWritten(manager, slot, entries);
  return slot;
}

BOOL KFSlotDeleteKeypose(id<PROAPIAccessing> manager, CMTime time, NSString *key) {
  UInt32 slot = KFSlotHolding(manager, key);
  NSArray<KFSlotEntry *> *listed = slot ? KFSlotListed(manager, slot) : nil;
  NSUInteger index = listed ? KFSlotEntryAt(manager, listed, time) : NSNotFound;
  if (index == NSNotFound) return NO;
  id<FxKeyframeAPI_v3> keyframes = [manager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  if ([keyframes removeKeyframeAtIndex:index fromParameter:slot andChannel:0]) return NO;
  NSMutableArray<KFSlotEntry *> *entries = [listed mutableCopy];
  [entries removeObjectAtIndex:index];
  KFSlotNoteWritten(manager, slot, entries);
  return YES;
}

BOOL KFSlotChangeKeypose(id<PROAPIAccessing> manager, CMTime time, NSString *key, KFPose *_Nullable (^change)(KFPose *keypose)) {
  UInt32 slot = KFSlotHolding(manager, key);
  NSArray<KFSlotEntry *> *listed = slot ? KFSlotListed(manager, slot) : nil;
  NSUInteger index = listed ? KFSlotEntryAt(manager, listed, time) : NSNotFound;
  KFPose *existing = index != NSNotFound ? listed[index].pose : nil;
  if (!existing || existing.empty) return NO;
  KFPose *pose = change(existing);
  if (!pose || [pose isEqual:existing]) return NO;
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  if (![set setCustomParameterValue:pose toParameter:slot atTime:listed[index].time]) return NO;
  NSMutableArray<KFSlotEntry *> *entries = [listed mutableCopy];
  entries[index] = [KFSlotEntry entryAt:listed[index].time pose:pose];
  KFSlotNoteWritten(manager, slot, entries);
  return YES;
}

BOOL KFSlotMoveKeypose(id<PROAPIAccessing> manager, CMTime from, CMTime to, NSString *key) {
  UInt32 slot = KFSlotHolding(manager, key);
  NSArray<KFSlotEntry *> *listed = slot ? KFSlotListed(manager, slot) : nil;
  NSUInteger index = listed ? KFSlotEntryAt(manager, listed, from) : NSNotFound;
  KFPose *pose = index != NSNotFound ? listed[index].pose : nil;
  if (!pose || pose.empty || KFSlotEntryAt(manager, listed, to) != NSNotFound) return NO;
  // Added first, so the slot never stands without keyframes, which would free
  // it (KFSlotLostKeyframes).
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  if (![set setCustomParameterValue:pose toParameter:slot atTime:to]) return NO;
  NSMutableArray<KFSlotEntry *> *entries = [listed mutableCopy];
  KFSlotEntry *moved = [KFSlotEntry entryAt:to pose:pose];
  NSUInteger at = 0;
  while (at < entries.count && entries[at].seconds < moved.seconds) ++at;
  [entries insertObject:moved atIndex:at];
  NSUInteger old = [entries indexOfObject:listed[index]];
  id<FxKeyframeAPI_v3> keyframes = [manager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  // Refused, the host keeps both keyframes, and so does the record.
  if ([keyframes removeKeyframeAtIndex:old fromParameter:slot andChannel:0]) {
    KFSlotNoteWritten(manager, slot, entries);
    return NO;
  }
  [entries removeObjectAtIndex:old];
  KFSlotNoteWritten(manager, slot, entries);
  return YES;
}
