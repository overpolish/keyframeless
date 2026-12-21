/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import "KFSlots.h"

NS_ASSUME_NONNULL_BEGIN

// Shared by KFSlotPool.m (the pool and its list), KFSlotRecord.m (what the
// renderer found and sampling), KFSlotEdits.m (keying, deleting and placing
// starts) and KFSlotReconcile.m (following the host's timeline).

KFSlotTable *_Nullable KFSlotTableRegistered(void);
BOOL KFSlotsList(id<PROAPIAccessing> manager, NSDictionary<NSNumber *, NSString *> *claimed);
void KFSlotShow(id<PROAPIAccessing> manager, UInt32 slot, BOOL shown);
// `slot`'s pose at `time` as the host holds it: the keyframe's on one, the
// one before's between; nil when it holds none.
KFPose *_Nullable KFSlotRead(id<PROAPIAccessing> manager, UInt32 slot, CMTime time);

// A keyframe of a slot: its time and its pose, nil when it could not be read.
// A slot's entries are in the host's keyframe order, so an entry's place is
// its index for the keyframe API.
@interface KFSlotEntry : NSObject
+ (instancetype)entryAt:(CMTime)time pose:(nullable KFPose *)pose;
@property(nonatomic, readonly) CMTime time;
@property(nonatomic, readonly, nullable) KFPose *pose;
@property(nonatomic, readonly) double seconds;
@end

// What the renderer last listed for `slot`, nil before it has.
NSArray<KFSlotEntry *> *_Nullable KFSlotListed(id<PROAPIAccessing> manager, UInt32 slot);
// The keyframes as the lane last left them, nil before it has seen any.
NSArray<KFSlotEntry *> *_Nullable KFSlotBaseline(id<PROAPIAccessing> manager, UInt32 slot);
// An edit's trail: the keyframes as the host has them before it and after
// each of its steps. The host applies each keyframe removal at once, as an
// undo step of its own, and an action's value writes together at its end as
// one more (docs/host/keyframes.md), so a trail is the keyframes before, then
// after each removal, then after all; an undo or redo passes through exactly
// those.
//
// Takes the last of `trail` as the slot's keyframes and as how the lane left
// them, remembers the trail (KFSlotRemember), and notes the write: the host
// shows keyframes a little after they are written, so the record is not
// compared with them until it has had time to.
void KFSlotNoteWritten(id<PROAPIAccessing> manager, UInt32 slot, NSArray<NSArray<KFSlotEntry *> *> *trail);
// Remembers the keyframes an edit passed through, for KFSlotUndone.
void KFSlotRemember(id<PROAPIAccessing> manager, UInt32 slot, NSArray<NSArray<KFSlotEntry *> *> *trail);
// Whether `entries` are the remembered layout one step before or after the
// slot's, as an undo or redo leaves them; if so the slot moves to it.
BOOL KFSlotUndone(id<PROAPIAccessing> manager, UInt32 slot, NSArray<KFSlotEntry *> *entries);
// Whether the lane wrote `slot` too recently for a record to show it.
BOOL KFSlotSettling(id<PROAPIAccessing> manager, UInt32 slot);
// Takes the record as how the lane left the slot, without writing.
void KFSlotAcceptListed(id<PROAPIAccessing> manager, UInt32 slot);

// The index of the entry within half a frame of `time`, or NSNotFound.
NSUInteger KFSlotEntryAt(id<PROAPIAccessing> manager, NSArray<KFSlotEntry *> *entries, CMTime time);
// Whether two times are within half a frame.
BOOL KFSlotSameTime(id<PROAPIAccessing> manager, double a, double b);

// Places the start of every keypose's transition `duration` before it, when
// that falls after the keypose before, and removes the rest, writing only the
// keyframes that differ and adding the host's keyframes after each removal to
// `trail`, whose last is the host's before it (KFSlotNoteWritten).
// Returns the entries as they are after, or nil when the host refuses a
// write. Inside a host action.
NSArray<KFSlotEntry *> *_Nullable KFSlotPlaceStarts(id<PROAPIAccessing> manager, UInt32 slot, NSArray<KFSlotEntry *> *entries,
                                                    NSMutableArray<NSArray<KFSlotEntry *> *> *trail);

NS_ASSUME_NONNULL_END
