/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import <CoreMedia/CoreMedia.h>
#import "KFPose.h"

NS_ASSUME_NONNULL_BEGIN

// Keyframed controls whose values are a plugin's own, kept in a pool of slots:
// custom parameters the plugin registers hidden and publishes in its Motion
// template, as the host shows only parameters published when a clip was made.
// Keyframing a control claims a free slot, named for the control and shown,
// so it has its own entry in the host's timeline, and a hidden string lists
// the claimed slots with the control each animates, such as `31=1:uColor`.
// Each keyframe is a keypose (KFPose) holding the transition into it, so the
// host's timeline shows only what the user set, and moving or stretching
// keyframes there keeps every transition's length. The lane writes keyframes
// only when asked: the host undoes each keyframe write as a step of its own
// (docs/host/keyframes.md), and a lane that answered changes with writes of
// its own would fight undo. Listing keyframes from the inspector can stall
// the host, so the renderer lists them (KFSlotsRecordKeyframes) and
// everything else reads that record.

// The plugin's pool: the hidden list parameter and `count` slots from
// `firstSlot`. Registered once, at load.
@interface KFSlotTable : NSObject
- (instancetype)initWithListParameter:(UInt32)listParameter firstSlot:(UInt32)firstSlot count:(NSUInteger)count;
@property(nonatomic, readonly) UInt32 listParameter, firstSlot;
@property(nonatomic, readonly) NSUInteger count;
- (BOOL)containsSlot:(NSUInteger)slot;
@end
void KFRegisterSlotTable(KFSlotTable *table);

// A control a slot animates, as the plugin describes it: its key, the name
// its slot shows, how many components a value has, whether it is a switch,
// which changes at a keypose without a transition, and optionally each
// component's range, which sizes Added Motion around a zero value.
@interface KFSlotControl : NSObject
- (instancetype)initWithKey:(NSString *)key
                       name:(NSString *)name
             componentCount:(NSUInteger)componentCount
                     switch:(BOOL)isSwitch
                      lower:(nullable NSArray<NSNumber *> *)lower
                      upper:(nullable NSArray<NSNumber *> *)upper;
@property(nonatomic, readonly, copy) NSString *key, *name;
@property(nonatomic, readonly) NSUInteger componentCount;
@property(nonatomic, readonly, getter=isSwitch) BOOL switchControl;
@property(nonatomic, readonly, copy, nullable) NSArray<NSNumber *> *lower, *upper;
@end

// The claimed slots, each with the key of the control it animates.
NSDictionary<NSNumber *, NSString *> *KFSlotsClaimed(id<PROAPIAccessing> manager);
// The slot animating control `key`, or 0.
UInt32 KFSlotHolding(id<PROAPIAccessing> manager, NSString *key);

// The clip's frame in seconds. A slot's keyframes sit on the Motion
// template's frames stretched over the clip (docs/host/time.md), so one is at
// the playhead when within half of one.
double KFSlotsFrame(id<PROAPIAccessing> manager);

// Lists each claimed slot's keyframes with their poses. For the renderer.
void KFSlotsRecordKeyframes(id<PROAPIAccessing> manager);

@class KFKeypose;

// Keyposes sampled as a slot moves through them: into each by its timing
// through MotionTiming, with each keypose's Added Motion during the hold after
// it, the last's until `clipEnd`, holding before the first. Made once for
// many samples, as a timing strip draws them. Keyposes whose values are not
// `control.componentCount` numbers are passed over; nil with none left.
@interface KFKeyposeSampler : NSObject
- (nullable instancetype)initWithKeyposes:(NSArray<KFKeypose *> *)keyposes control:(KFSlotControl *)control clipEnd:(double)clipEnd;
// `control.componentCount` numbers at `seconds`.
- (BOOL)sampleAt:(double)seconds values:(double *)values;
@end

// `slot`'s value for `control` at `time`, `control.componentCount` numbers,
// moving into each keypose by its timing through MotionTiming, with each
// keypose's Added Motion during the hold after it, the last's until the
// clip's last frame. Before the renderer has listed the slot, the value the
// host holds. Returns NO when the slot holds nothing for the control.
BOOL KFSlotSample(id<PROAPIAccessing> manager, UInt32 slot, KFSlotControl *control, CMTime time, double *values);

// A keypose as the inspector shows it: its time in seconds and its pose.
@interface KFKeypose : NSObject
+ (instancetype)keyposeAt:(double)time pose:(KFPose *)pose;
@property(nonatomic, readonly) double time;
@property(nonatomic, readonly) KFPose *pose;
@end
// Each keyframed control's keyposes, by its key, in time order, as the
// renderer last listed them; empty before it has.
NSDictionary<NSString *, NSArray<KFKeypose *> *> *KFSlotsKeyposes(id<PROAPIAccessing> manager);

// Keys `control` at `time` with `values`: the keypose there takes them and
// keeps its timing; elsewhere a new keypose eases in over the default timing,
// a switch's at once. The first keyframe claims a free slot. Returns the
// slot, or 0 when none is free or the host refuses. Inside a host action.
UInt32 KFSlotKey(id<PROAPIAccessing> manager, CMTime time, KFSlotControl *control, NSArray<NSNumber *> *values);

// Deletes control `key`'s keypose at `time`. Returns whether there was one.
// Inside a host action.
BOOL KFSlotDeleteKeypose(id<PROAPIAccessing> manager, CMTime time, NSString *key);

// Moves the keypose of `key` at `from`, within half a frame, to `to`, keeping
// its pose, so its transition keeps its length; it may pass other keyposes.
// The host has no call that moves a title's keyframe, so the keypose is added
// at `to` and then removed from `from`: two keyframe calls, two undo steps.
// NO with no keypose at `from`, another at `to`, or the host refusing. Inside
// a host action.
BOOL KFSlotMoveKeypose(id<PROAPIAccessing> manager, CMTime from, CMTime to, NSString *key);

// Rewrites the keypose of `key` at `time`, within half a frame, as `change`
// returns it, at the keypose's own time: one keyframe write. NO with no
// keypose there or no change. Inside a host action.
BOOL KFSlotChangeKeypose(id<PROAPIAccessing> manager, CMTime time, NSString *key, KFPose *_Nullable (^change)(KFPose *keypose));

// Whether the renderer found claimed `slot` without keyframes, in a count
// begun more than a second after the lane last wrote it, as the host adds a
// keyframe a little after it is asked: the user removed them all.
BOOL KFSlotLostKeyframes(id<PROAPIAccessing> manager, UInt32 slot);
// Frees `slot`: empty, unnamed, hidden and off the claimed list. Inside a
// host action.
void KFSlotRelease(id<PROAPIAccessing> manager, CMTime time, UInt32 slot);

// Shows the claimed slots whose controls `names` offers, named from it, and
// hides the rest, keeping their keyframes. A name given at run time is the
// plugin's to give again as a project opens. Inside a host action.
void KFSlotsFollow(id<PROAPIAccessing> manager, NSDictionary<NSString *, NSString *> *names);

NS_ASSUME_NONNULL_END
