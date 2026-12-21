/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import "KFSlots.h"

NS_ASSUME_NONNULL_BEGIN

// Shared by KFSlotPool.m (the pool and its list), KFSlotRecord.m (what the
// renderer found and sampling) and KFSlotEdits.m (keying and deleting).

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
// Takes `entries` as the slot's keyframes and notes the write: the host shows
// keyframes a little after they are written, so a count begun before they
// can have landed is not taken.
void KFSlotNoteWritten(id<PROAPIAccessing> manager, UInt32 slot, NSArray<KFSlotEntry *> *entries);

// The index of the entry within half a frame of `time`, or NSNotFound.
NSUInteger KFSlotEntryAt(id<PROAPIAccessing> manager, NSArray<KFSlotEntry *> *entries, CMTime time);
// Whether two times are within half a frame.
BOOL KFSlotSameTime(id<PROAPIAccessing> manager, double a, double b);

NS_ASSUME_NONNULL_END
