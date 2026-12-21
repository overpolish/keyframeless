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

// What the renderer last found of each claimed slot of an effect and when the
// lane last wrote it, for the inspector, which cannot list keyframes itself.
@interface KFSlotSeen : NSObject
@property(nonatomic) CFAbsoluteTime written, counted;
@property(nonatomic, copy, nullable) NSArray<KFSlotEntry *> *keyframes;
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

void KFSlotNoteWritten(id<PROAPIAccessing> manager, UInt32 slot, NSArray<KFSlotEntry *> *entries) {
  KFSlotNote(manager, slot, ^(KFSlotSeen *seen) {
    seen.keyframes = entries;
    seen.written = CFAbsoluteTimeGetCurrent();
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
      if (entry.pose && !entry.pose.empty) [keyposes addObject:[KFKeypose keyposeAt:entry.seconds pose:entry.pose]];
    all[claimed[slot]] = keyposes;
  }
  return all;
}

static BOOL KFSlotHeldValues(KFPose *pose, KFSlotControl *control, double *values) {
  if (pose.values.count != control.componentCount) return NO;
  for (NSUInteger c = 0; c < control.componentCount; ++c) values[c] = pose.values[c].doubleValue;
  return YES;
}

// The clip's last frame on the media clock keyframes sit on, a frame before
// its end (docs/host/time.md), or NAN while the host has no clip placed.
static double KFSlotClipEnd(id<PROAPIAccessing> manager) {
  id<FxTimingAPI_v4> timing = [manager apiForProtocol:@protocol(FxTimingAPI_v4)];
  CMTime start = kCMTimeInvalid, duration = kCMTimeInvalid;
  [timing startTimeForEffect:&start];
  [timing durationTimeForEffect:&duration];
  if (!CMTIME_IS_NUMERIC(start) || !CMTIME_IS_NUMERIC(duration)) return NAN;
  return CMTimeGetSeconds(start) + CMTimeGetSeconds(duration) - KFSlotsFrame(manager);
}

// MotionTiming takes times from zero, so arrivals and the sample are taken
// from the first keypose's. MotionTiming plays a keypose's Added Motion
// during the hold before the next arrival, so the last keypose's ends at an
// arrival of its own values at the clip's last frame.
@implementation KFKeyposeSampler {
  NSUInteger _components, _count;
  double _origin;
  NSMutableData *_numbers, *_destinations, *_ranges;
}

- (nullable instancetype)initWithKeyposes:(NSArray<KFKeypose *> *)keyposes control:(KFSlotControl *)control clipEnd:(double)clipEnd {
  NSUInteger components = control.componentCount;
  NSMutableArray<KFKeypose *> *usable = [NSMutableArray array];
  for (KFKeypose *keypose in keyposes)
    if (keypose.pose.values.count == components && (!usable.count || keypose.time > usable.lastObject.time)) [usable addObject:keypose];
  if (!usable.count || !components || !(self = [super init])) return nil;
  KFKeypose *last = usable.lastObject;
  BOOL moving = !control.isSwitch && last.pose.addedMotion != MTAddedMotionNone && clipEnd > last.time;
  _components = components;
  _count = usable.count + (moving ? 1 : 0);
  _origin = usable.firstObject.time;
  _numbers = [NSMutableData dataWithLength:usable.count * components * sizeof(double)];
  _destinations = [NSMutableData dataWithLength:_count * sizeof(MTDestination)];
  _ranges = [NSMutableData dataWithLength:2 * components * sizeof(double)];
  double *value = _numbers.mutableBytes, *lower = _ranges.mutableBytes, *upper = lower + components;
  BOOL ranged = control.lower.count == components && control.upper.count == components;
  for (NSUInteger c = 0; ranged && c < components; ++c) {
    lower[c] = control.lower[c].doubleValue;
    upper[c] = control.upper[c].doubleValue;
  }
  MTDestination *destination = _destinations.mutableBytes;
  for (NSUInteger i = 0; i < usable.count; ++i) {
    KFPose *pose = usable[i].pose;
    for (NSUInteger c = 0; c < components; ++c) value[i * components + c] = pose.values[c].doubleValue;
    destination[i] = (MTDestination){
        .arrival = usable[i].time - _origin,
        .duration = control.isSwitch ? 0 : pose.timing.duration,
        .values = value + i * components,
        .easing = control.isSwitch ? MTEasingLinear : pose.easing,
        .easingStrength = control.isSwitch ? MTEasingStrengthNormal : pose.easingStrength,
        .addedMotion = control.isSwitch ? MTAddedMotionNone : pose.addedMotion,
        .modulationMins = ranged ? lower : NULL,
        .modulationMaxs = ranged ? upper : NULL,
        .modulationRangeCount = ranged ? components : 0,
        .motionAmount = pose.timing.amount * KFMotionShare,
        .motionSpeed = pose.timing.speed,
        .motionSeed = pose.timing.seed,
    };
  }
  if (moving)
    destination[usable.count] = (MTDestination){
        .arrival = clipEnd - _origin,
        .values = destination[usable.count - 1].values,
        .easing = MTEasingLinear,
        .addedMotion = MTAddedMotionNone,
    };
  return self;
}

- (BOOL)sampleAt:(double)seconds values:(double *)values {
  return MTSample(_destinations.bytes, _count, _components, seconds - _origin, values);
}

@end

BOOL KFSlotSample(id<PROAPIAccessing> manager, UInt32 slot, KFSlotControl *control, CMTime time, double *values) {
  NSArray<KFSlotEntry *> *entries = KFSlotListed(manager, slot);
  if (!entries) return control.componentCount && KFSlotHeldValues(KFSlotRead(manager, slot, time), control, values);
  if (!CMTIME_IS_NUMERIC(time)) return NO;
  NSMutableArray<KFKeypose *> *keyposes = [NSMutableArray arrayWithCapacity:entries.count];
  for (KFSlotEntry *entry in entries)
    if (entry.pose) [keyposes addObject:[KFKeypose keyposeAt:entry.seconds pose:entry.pose]];
  KFPose *last = entries.lastObject.pose;
  double end = !control.isSwitch && last.addedMotion != MTAddedMotionNone ? KFSlotClipEnd(manager) : NAN;
  KFKeyposeSampler *sampler = [[KFKeyposeSampler alloc] initWithKeyposes:keyposes control:control clipEnd:end];
  return [sampler sampleAt:CMTimeGetSeconds(time) values:values];
}
