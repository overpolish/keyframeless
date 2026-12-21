/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFSlots_Private.h"

@implementation KFSlotEntry

+ (instancetype)entryAt:(CMTime)time pose:(KFPose *)pose {
  KFSlotEntry *entry = [[self alloc] init];
  entry->_time = time;
  entry->_pose = pose;
  return entry;
}

- (double)seconds {
  return CMTimeGetSeconds(_time);
}

@end

// What the renderer last found of each claimed slot of an effect, how the
// lane last left it and when, for the inspector, which cannot list keyframes
// itself.
@interface KFSlotSeen : NSObject
@property(nonatomic) CFAbsoluteTime written, counted;
@property(nonatomic, copy, nullable) NSArray<KFSlotEntry *> *keyframes, *baseline;
// Remembered layouts in order, each a keyframe's time by its identity, and
// the one the slot is at.
@property(nonatomic, nullable) NSMutableArray<NSDictionary<NSString *, NSNumber *> *> *layouts;
@property(nonatomic) NSUInteger position;
@end

@implementation KFSlotSeen
@end

static void KFSlotNote(id<PROAPIAccessing> manager, UInt32 slot, void (^change)(KFSlotSeen *seen)) {
  static NSMutableDictionary<NSString *, KFSlotSeen *> *all;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    all = [NSMutableDictionary dictionary];
  });
  NSString *key = [NSString stringWithFormat:@"%p:%u", (__bridge void *)manager, (unsigned)slot];
  @synchronized(all) {
    if (!all[key]) all[key] = [[KFSlotSeen alloc] init];
    change(all[key]);
  }
}

// The host adds a keyframe a little after it is asked to, so a count taken
// just after a write can still miss it.
static const CFAbsoluteTime KFSlotSettlingTime = 1;

NSArray<KFSlotEntry *> *KFSlotListed(id<PROAPIAccessing> manager, UInt32 slot) {
  __block NSArray<KFSlotEntry *> *keyframes = nil;
  KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
    keyframes = seen.keyframes;
  });
  return keyframes;
}

NSArray<KFSlotEntry *> *KFSlotBaseline(id<PROAPIAccessing> manager, UInt32 slot) {
  __block NSArray<KFSlotEntry *> *baseline = nil;
  KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
    baseline = seen.baseline;
  });
  return baseline;
}

void KFSlotNoteWritten(id<PROAPIAccessing> manager, UInt32 slot, NSArray<NSArray<KFSlotEntry *> *> *trail) {
  KFSlotRemember(manager, slot, trail);
  KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
    seen.keyframes = trail.lastObject;
    seen.baseline = trail.lastObject;
    seen.written = CFAbsoluteTimeGetCurrent();
  });
}

// A keyframe's identity: its role, its identifier and which of the slot's
// keyframes with both it is, as copying keyframes in the host copies values.
// Keyframes that could not be read have none.
static NSDictionary<NSString *, NSNumber *> *KFSlotLayout(NSArray<KFSlotEntry *> *entries) {
  NSMutableDictionary<NSString *, NSNumber *> *layout = [NSMutableDictionary dictionary];
  NSMutableDictionary<NSString *, NSNumber *> *seen = [NSMutableDictionary dictionary];
  for (KFSlotEntry *entry in entries) {
    if (!entry.pose) continue;
    NSString *base = [NSString stringWithFormat:@"%ld:%u", (long)entry.pose.role, entry.pose.identifier];
    NSUInteger nth = seen[base].unsignedIntegerValue;
    seen[base] = @(nth + 1);
    layout[[NSString stringWithFormat:@"%@#%lu", base, (unsigned long)nth]] = @(entry.seconds);
  }
  return layout;
}

// The layouts a slot remembers, enough for any run of undos a user makes.
static const NSUInteger KFSlotLayoutsKept = 400;

static BOOL KFSlotSameLayout(id<PROAPIAccessing> manager, NSDictionary<NSString *, NSNumber *> *a, NSDictionary<NSString *, NSNumber *> *b) {
  if (a.count != b.count) return NO;
  for (NSString *key in a)
    if (!b[key] || !KFSlotSameTime(manager, a[key].doubleValue, b[key].doubleValue)) return NO;
  return YES;
}

// A new edit drops the layouts after where undo had stepped back to, as the
// host's own redo stack does.
void KFSlotRemember(id<PROAPIAccessing> manager, UInt32 slot, NSArray<NSArray<KFSlotEntry *> *> *trail) {
  NSMutableArray<NSDictionary<NSString *, NSNumber *> *> *layouts = [NSMutableArray array];
  for (NSArray<KFSlotEntry *> *entries in trail) [layouts addObject:KFSlotLayout(entries)];
  KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
    if (!seen.layouts) seen.layouts = [NSMutableArray array];
    NSUInteger keep = MIN(seen.layouts.count, seen.position + 1);
    [seen.layouts removeObjectsInRange:NSMakeRange(keep, seen.layouts.count - keep)];
    for (NSDictionary<NSString *, NSNumber *> *layout in layouts)
      if (!seen.layouts.count || !KFSlotSameLayout(manager, seen.layouts.lastObject, layout)) [seen.layouts addObject:layout];
    if (seen.layouts.count > KFSlotLayoutsKept)
      [seen.layouts removeObjectsInRange:NSMakeRange(0, seen.layouts.count - KFSlotLayoutsKept)];
    seen.position = seen.layouts.count ? seen.layouts.count - 1 : 0;
  });
}

// An undo or redo moves one step through the layouts, as the host's undo
// stack does, so only the layout either side of where the slot is counts:
// one further off is as likely an edit that happens to match an earlier step.
BOOL KFSlotUndone(id<PROAPIAccessing> manager, UInt32 slot, NSArray<KFSlotEntry *> *entries) {
  NSDictionary<NSString *, NSNumber *> *layout = KFSlotLayout(entries);
  __block BOOL undone = NO;
  KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
    NSUInteger at = seen.position;
    if (at > 0 && at - 1 < seen.layouts.count && KFSlotSameLayout(manager, layout, seen.layouts[at - 1])) {
      seen.position = at - 1;
      undone = YES;
    } else if (at + 1 < seen.layouts.count && KFSlotSameLayout(manager, layout, seen.layouts[at + 1])) {
      seen.position = at + 1;
      undone = YES;
    }
  });
  return undone;
}

BOOL KFSlotSettling(id<PROAPIAccessing> manager, UInt32 slot) {
  __block BOOL settling = NO;
  KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
    settling = seen.counted <= seen.written + KFSlotSettlingTime;
  });
  return settling;
}

void KFSlotAcceptListed(id<PROAPIAccessing> manager, UInt32 slot) {
  KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
    seen.baseline = seen.keyframes;
  });
}

BOOL KFSlotLostKeyframes(id<PROAPIAccessing> manager, UInt32 slot) {
  __block BOOL lost = NO;
  KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
    lost = seen.keyframes && !seen.keyframes.count && seen.counted > seen.written + KFSlotSettlingTime;
  });
  return lost;
}

void KFSlotsRecordKeyframes(id<PROAPIAccessing> manager) {
  id<FxKeyframeAPI_v3> api = [manager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  if (!api) return;
  for (NSNumber *number in KFSlotsClaimed(manager)) {
    UInt32 slot = number.unsignedIntValue;
    // When the read began: a keyframe added after it may not be in it.
    CFAbsoluteTime reading = CFAbsoluteTimeGetCurrent();
    NSUInteger count = 0;
    if ([api keyframeCount:&count forParameter:slot andChannel:0]) continue;
    NSMutableArray<KFSlotEntry *> *listed = [NSMutableArray arrayWithCapacity:count];
    for (NSUInteger i = 0; i < count; ++i) {
      FxKeyframe keyframe;
      FxInitKeyframe(keyframe, kFxKeyframe_CurrentVersion);
      if ([api keyframe:&keyframe forParameter:slot channel:0 andIndex:i]) break;
      [listed addObject:[KFSlotEntry entryAt:keyframe.time pose:KFSlotRead(manager, slot, keyframe.time)]];
    }
    if (listed.count != count) continue;
    // A count begun while the lane's last write settles may not show it, and
    // the lane already knows what it wrote.
    KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
      if (reading <= seen.written + KFSlotSettlingTime) return;
      seen.keyframes = listed;
      seen.counted = reading;
      if (!seen.baseline) seen.baseline = listed;
    });
  }
}

NSUInteger KFSlotEntryAt(id<PROAPIAccessing> manager, NSArray<KFSlotEntry *> *entries, CMTime time) {
  double now = CMTimeGetSeconds(time);
  for (NSUInteger i = 0; i < entries.count; ++i)
    if (KFSlotSameTime(manager, entries[i].seconds, now)) return i;
  return NSNotFound;
}

@implementation KFKeypose

+ (instancetype)keyposeAt:(double)time pose:(KFPose *)pose {
  KFKeypose *keypose = [[self alloc] init];
  keypose->_time = time;
  keypose->_pose = pose;
  return keypose;
}

@end

NSDictionary<NSString *, NSArray<KFKeypose *> *> *KFSlotsKeyposes(id<PROAPIAccessing> manager) {
  NSDictionary<NSNumber *, NSString *> *claimed = KFSlotsClaimed(manager);
  NSMutableDictionary<NSString *, NSArray<KFKeypose *> *> *all = [NSMutableDictionary dictionary];
  for (NSNumber *slot in claimed) {
    NSMutableArray<KFKeypose *> *keyposes = [NSMutableArray array];
    for (KFSlotEntry *entry in KFSlotListed(manager, slot.unsignedIntValue))
      if (entry.pose && entry.pose.role == KFPoseRoleKeypose && !entry.pose.empty)
        [keyposes addObject:[KFKeypose keyposeAt:entry.seconds pose:entry.pose]];
    all[claimed[slot]] = keyposes;
  }
  return all;
}

static BOOL KFSlotHeldValues(KFPose *pose, KFSlotControl *control, double *values) {
  if (pose.values.count != control.componentCount) return NO;
  for (NSUInteger c = 0; c < control.componentCount; ++c) values[c] = pose.values[c].doubleValue;
  return YES;
}

// MotionTiming takes times from zero, so arrivals and the sample are taken
// from the first keypose's.
BOOL KFSlotSample(id<PROAPIAccessing> manager, UInt32 slot, KFSlotControl *control, CMTime time, double *values) {
  NSUInteger components = control.componentCount;
  NSArray<KFSlotEntry *> *entries = KFSlotListed(manager, slot);
  if (!entries) return components && KFSlotHeldValues(KFSlotRead(manager, slot, time), control, values);
  NSMutableArray<KFSlotEntry *> *keyposes = [NSMutableArray array];
  for (KFSlotEntry *entry in entries)
    if (entry.pose.role == KFPoseRoleKeypose && entry.pose.values.count == components &&
        (!keyposes.count || entry.seconds > keyposes.lastObject.seconds))
      [keyposes addObject:entry];
  if (!keyposes.count || !components || !CMTIME_IS_NUMERIC(time)) return NO;
  NSMutableData *numbers = [NSMutableData dataWithLength:keyposes.count * components * sizeof(double)];
  NSMutableData *destinations = [NSMutableData dataWithLength:keyposes.count * sizeof(MTDestination)];
  NSMutableData *ranges = [NSMutableData dataWithLength:2 * components * sizeof(double)];
  double *value = numbers.mutableBytes, *lower = ranges.mutableBytes, *upper = lower + components;
  BOOL ranged = control.lower.count == components && control.upper.count == components;
  for (NSUInteger c = 0; ranged && c < components; ++c) {
    lower[c] = control.lower[c].doubleValue;
    upper[c] = control.upper[c].doubleValue;
  }
  MTDestination *destination = destinations.mutableBytes;
  double origin = keyposes.firstObject.seconds;
  for (NSUInteger i = 0; i < keyposes.count; ++i) {
    KFPose *pose = keyposes[i].pose;
    for (NSUInteger c = 0; c < components; ++c) value[i * components + c] = pose.values[c].doubleValue;
    destination[i] = (MTDestination){
        .arrival = keyposes[i].seconds - origin,
        .duration = control.isSwitch ? 0 : pose.timing.duration,
        .values = value + i * components,
        .easing = control.isSwitch ? MTEasingLinear : pose.easing,
        .addedMotion = control.isSwitch ? MTAddedMotionNone : pose.addedMotion,
        .modulationMins = ranged ? lower : NULL,
        .modulationMaxs = ranged ? upper : NULL,
        .modulationRangeCount = ranged ? components : 0,
        .customMotion = true,
        .motionAmount = pose.timing.amount,
        .motionSpeed = pose.timing.speed,
    };
  }
  return MTSample(destination, keyposes.count, components, CMTimeGetSeconds(time) - origin, values);
}
