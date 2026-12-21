/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import <AppKit/AppKit.h>

#import "KFSlots_Private.h"

// Whether two lists hold the same keyframes, each at the same time.
static BOOL KFSlotSameEntries(id<PROAPIAccessing> manager, NSArray<KFSlotEntry *> *a, NSArray<KFSlotEntry *> *b) {
  if (a.count != b.count) return NO;
  for (NSUInteger i = 0; i < a.count; ++i)
    if (a[i].pose.role != b[i].pose.role || a[i].pose.identifier != b[i].pose.identifier ||
        !KFSlotSameTime(manager, a[i].seconds, b[i].seconds))
      return NO;
  return YES;
}

// Whether the record shows an edit made in the host's timeline. Keyframes as
// an undo or redo of a remembered edit leaves them are taken as they are,
// with nothing written: the lane cannot tell an undo from an edit by what the
// host says, and writing over an undo, which the host steps back one
// keyframe write at a time, would take the next undo's place.
static BOOL KFSlotNeedsReconcile(id<PROAPIAccessing> manager, UInt32 slot) {
  NSArray<KFSlotEntry *> *listed = KFSlotListed(manager, slot), *baseline = KFSlotBaseline(manager, slot);
  if (!listed || !baseline || KFSlotSettling(manager, slot) || KFSlotSameEntries(manager, listed, baseline)) return NO;
  if (!KFSlotUndone(manager, slot, listed)) return YES;
  KFSlotAcceptListed(manager, slot);
  return NO;
}

// A drag in the host's timeline moves keyframes as it goes and ends with no
// callback, so the lane follows only once the mouse is up.
BOOL KFSlotsNeedReconcile(id<PROAPIAccessing> manager) {
  if (NSEvent.pressedMouseButtons) return NO;
  for (NSNumber *slot in KFSlotsClaimed(manager))
    if (KFSlotNeedsReconcile(manager, slot.unsignedIntValue)) return YES;
  return NO;
}

static NSDictionary<NSNumber *, NSNumber *> *KFSlotTimes(NSArray<KFSlotEntry *> *entries, KFPoseRole role) {
  NSMutableDictionary<NSNumber *, NSNumber *> *times = [NSMutableDictionary dictionary];
  for (KFSlotEntry *entry in entries)
    if (entry.pose && entry.pose.role == role) times[@(entry.pose.identifier)] = @(entry.seconds);
  return times;
}

// A keypose left where it was takes its transition's length from where its
// start now is, or none when its start was deleted; a moved keypose keeps its
// length, its start following when the starts are placed again. Keyframes
// stretched together, as trimming a title stretches them, all move, so every
// transition keeps its length.
static NSMutableArray<KFSlotEntry *> *KFSlotRetimed(id<PROAPIAccessing> manager, UInt32 slot, NSArray<KFSlotEntry *> *before,
                                                    NSArray<KFSlotEntry *> *listed) {
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  NSDictionary<NSNumber *, NSNumber *> *keyposes = KFSlotTimes(before, KFPoseRoleKeypose);
  NSDictionary<NSNumber *, NSNumber *> *starts = KFSlotTimes(before, KFPoseRoleStart), *now = KFSlotTimes(listed, KFPoseRoleStart);
  NSMutableArray<KFSlotEntry *> *entries = [listed mutableCopy];
  for (NSUInteger i = 0; i < entries.count; ++i) {
    KFPose *pose = entries[i].pose;
    NSNumber *identifier = @(pose.identifier), *was = keyposes[identifier], *start = starts[identifier];
    if (pose.role != KFPoseRoleKeypose || !was || !start || !KFSlotSameTime(manager, was.doubleValue, entries[i].seconds)) continue;
    NSNumber *moved = now[identifier];
    if (moved && KFSlotSameTime(manager, moved.doubleValue, start.doubleValue)) continue;
    double duration = moved ? MAX(0, entries[i].seconds - moved.doubleValue) : 0;
    KFPose *retimed = [pose poseByReplacingTiming:[pose.timing timingByReplacingDuration:duration]];
    if (![set setCustomParameterValue:retimed toParameter:slot atTime:entries[i].time]) continue;
    entries[i] = [KFSlotEntry entryAt:entries[i].time pose:retimed];
  }
  return entries;
}

void KFSlotsReconcile(id<PROAPIAccessing> manager) {
  for (NSNumber *number in KFSlotsClaimed(manager)) {
    UInt32 slot = number.unsignedIntValue;
    if (!KFSlotNeedsReconcile(manager, slot)) continue;
    // The answer's trail begins with the user's edit, after the keyframes
    // before it, so undoing either is a step back through it.
    NSArray<KFSlotEntry *> *listed = KFSlotListed(manager, slot), *before = KFSlotBaseline(manager, slot);
    NSArray<KFSlotEntry *> *retimed = KFSlotRetimed(manager, slot, before, listed);
    NSMutableArray<NSArray<KFSlotEntry *> *> *trail = [NSMutableArray arrayWithObject:retimed];
    NSArray<KFSlotEntry *> *placed = KFSlotPlaceStarts(manager, slot, retimed, trail);
    [trail addObject:placed ?: retimed];
    KFSlotNoteWritten(manager, slot, trail);
  }
}
