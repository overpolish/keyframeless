/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Slots: keyframing a control claims a free slot and keys keyposes, each
// transition's start placed before its keypose; samples move into keyposes
// through MotionTiming, switches without a transition; deleting a keypose
// takes its start; edits in the host's timeline are followed once the record
// shows them; emptied slots are freed and slots follow the plugin's controls.
#import "SlotHost.h"
@import PoseLanes;

#import <assert.h>
#import <stdio.h>

static const UInt32 List = 27, First = 31;

static SlotHost *Host(void) {
  KFRegisterSlotTable([[KFSlotTable alloc] initWithListParameter:List firstSlot:First count:4]);
  SlotHost *host = [SlotHost new];
  host.values[@(List)] = @"";
  for (UInt32 slot = First; slot < First + 4; ++slot) host.values[@(slot)] = [KFPose emptyPose];
  return host;
}

static CMTime At(double seconds) {
  return CMTimeMakeWithSeconds(seconds, 6000);
}

static KFSlotControl *Control(NSString *key, NSUInteger components, BOOL isSwitch) {
  return [[KFSlotControl alloc] initWithKey:key name:[key stringByAppendingString:@" Name"] componentCount:components
                                     switch:isSwitch lower:nil upper:nil];
}

static KFPose *Pose(SlotHost *host, UInt32 slot, NSUInteger index) {
  return host.keyframes[@(slot)][index][1];
}

static BOOL Times(SlotHost *host, UInt32 slot, NSArray<NSNumber *> *expected) {
  NSArray<NSNumber *> *times = [host timesOf:slot];
  if (times.count != expected.count) return NO;
  for (NSUInteger i = 0; i < times.count; ++i)
    if (fabs(times[i].doubleValue - expected[i].doubleValue) > 1e-3) return NO;
  return YES;
}

static double Sample(SlotHost *host, UInt32 slot, KFSlotControl *control, double seconds) {
  double value = NAN;
  assert(KFSlotSample(host, slot, control, At(seconds), &value));
  return value;
}

// The record shows the lane's writes once they have had time to land.
static void Settle(SlotHost *host) {
  [NSThread sleepForTimeInterval:1.05];
  KFSlotsRecordKeyframes(host);
}

// A keypose keeps its values, place, timing and identity through saving; a
// damaged one reads as empty, and an unknown easing as Smooth.
static void testPosesAreSaved(void) {
  KFPose *keypose = [[KFPose keyposeWithValues:@[ @1, @2 ]] poseByReplacingTiming:[[KFPoseTiming alloc] initWithDuration:1.5 amount:2 speed:0.5 seed:7]];
  NSData *data = [NSKeyedArchiver archivedDataWithRootObject:keypose requiringSecureCoding:YES error:nil];
  assert([[NSKeyedUnarchiver unarchivedObjectOfClass:KFPose.class fromData:data error:nil] isEqual:keypose]);
  KFPose *start = [KFPose startOf:keypose holding:@[ @0, @0 ]];
  assert(start.role == KFPoseRoleStart && start.identifier == keypose.identifier && keypose.identifier != 0);
  NSKeyedArchiver *damaged = [[NSKeyedArchiver alloc] initRequiringSecureCoding:YES];
  [damaged encodeObject:@[ @1, @"two" ] forKey:@"values"];
  [damaged encodeInteger:99 forKey:@"easing"];
  [damaged finishEncoding];
  KFPose *read = [[KFPose alloc] initWithCoder:[[NSKeyedUnarchiver alloc] initForReadingFromData:damaged.encodedData error:nil]];
  assert(read.empty && read.easing == MTEasingSmooth && read.timing.duration == 0.5);
}

// The first keyframe claims a slot, listed, named and shown, with a keypose
// and no start. A later keypose eases in over half a second from a start
// placed before it, holding the value before; one closer than that takes the
// whole gap with no start. A value set on a keypose keeps its timing; on a
// start, the start becomes a keypose, easing in from a start of its own, and
// the keypose after it, now only a start's length away, takes the gap.
static void testKeyingPlacesStarts(void) {
  SlotHost *host = Host();
  KFSlotControl *color = Control(@"1:uColor", 4, NO);
  UInt32 slot = KFSlotKey(host, At(1), color, @[ @1, @0, @0, @1 ]);
  assert(slot == First && [host.values[@(List)] isEqualToString:@"31=1:uColor"] && [host.names[@(slot)] isEqualToString:@"1:uColor Name"]);
  assert(!(host.flags[@(slot)].unsignedIntValue & kFxParameterFlag_HIDDEN) && Times(host, slot, @[ @1 ]));
  assert(KFSlotKey(host, At(3), color, @[ @0, @0, @1, @1 ]) == slot && Times(host, slot, @[ @1, @2.5, @3 ]));
  KFPose *start = Pose(host, slot, 1), *keypose = Pose(host, slot, 2);
  assert(start.role == KFPoseRoleStart && start.identifier == keypose.identifier && [start.values isEqualToArray:Pose(host, slot, 0).values]);
  assert(KFSlotKey(host, At(3.2), color, @[ @0, @1, @0, @1 ]) && Times(host, slot, @[ @1, @2.5, @3, @3.2 ]));
  assert(KFSlotKey(host, At(3), color, @[ @1, @1, @1, @1 ]) && Pose(host, slot, 2).identifier == keypose.identifier);
  assert([Pose(host, slot, 2).values isEqualToArray:(@[ @1, @1, @1, @1 ])] && Pose(host, slot, 2).timing.duration == 0.5);
  assert(KFSlotKey(host, At(2.5), color, @[ @0, @0, @0, @1 ]) && Pose(host, slot, 2).role == KFPoseRoleKeypose);
  assert(Times(host, slot, @[ @1, @2, @2.5, @3, @3.2 ]) && Pose(host, slot, 1).role == KFPoseRoleStart);
  assert(KFSlotHolding(host, @"1:uColor") == slot);
}

// A sample holds until the transition, moves into the keypose by its easing
// and holds after, and before the first; a switch changes at its keypose, with
// no transition or start.
static void testSamplesEaseIntoKeyposes(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO), *shown = Control(@"0:uShown", 1, YES);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]);
  KFSlotKey(host, At(3), width, @[ @100 ]);
  assert(Sample(host, slot, width, 0.5) == 0 && Sample(host, slot, width, 2.4) == 0);
  assert(fabs(Sample(host, slot, width, 2.75) - 50) < 1e-6 && fabs(Sample(host, slot, width, 2.625) - 15.625) < 1e-6);
  assert(Sample(host, slot, width, 3) == 100 && Sample(host, slot, width, 5) == 100);
  UInt32 toggle = KFSlotKey(host, At(1), shown, @[ @0 ]);
  KFSlotKey(host, At(3), shown, @[ @1 ]);
  assert(Times(host, toggle, @[ @1, @3 ]) && Sample(host, toggle, shown, 2.99) == 0 && Sample(host, toggle, shown, 3) == 1);
  // A switch's keypose with a transition stored still changes at once.
  host.keyframes[@(toggle)][1][1] = [Pose(host, toggle, 1) poseByReplacingTiming:[KFPoseTiming defaultTiming]];
  Settle(host);
  assert(Sample(host, toggle, shown, 2.9) == 0 && Sample(host, toggle, shown, 3) == 1);
  NSDictionary<NSString *, NSArray<KFKeypose *> *> *keyposes = KFSlotsKeyposes(host);
  assert(keyposes[@"0:uWidth"].count == 2 && fabs(keyposes[@"0:uWidth"][1].time - 3) < 1e-3);
}

// Deleting a keypose takes its start; the keypose after keeps its own, or, now
// first, loses it. A start is not a keypose to delete.
static void testDeletingKeyposes(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]);
  KFSlotKey(host, At(3), width, @[ @50 ]);
  KFSlotKey(host, At(5), width, @[ @100 ]);
  assert(Times(host, slot, @[ @1, @2.5, @3, @4.5, @5 ]));
  assert(!KFSlotDeleteKeypose(host, At(4.5), @"0:uWidth") && !KFSlotDeleteKeypose(host, At(2), @"0:uWidth"));
  assert(KFSlotDeleteKeypose(host, At(3), @"0:uWidth") && Times(host, slot, @[ @1, @4.5, @5 ]));
  assert([Pose(host, slot, 1).values isEqualToArray:@[ @0 ]]);
  assert(KFSlotDeleteKeypose(host, At(1), @"0:uWidth") && Times(host, slot, @[ @5 ]));
}

// Edits in the host's timeline, once the record shows them: a moved keypose
// keeps its transition and its start follows; a moved start sets the length;
// a deleted start makes a cut; a deleted keypose takes its start; keyframes
// stretched together keep their lengths.
static void testFollowingTheTimeline(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]);
  KFSlotKey(host, At(3), width, @[ @100 ]);
  Settle(host);
  assert(!KFSlotsNeedReconcile(host));
  [host move:slot from:3 to:4];
  Settle(host);
  assert(KFSlotsNeedReconcile(host));
  KFSlotsReconcile(host);
  assert(Times(host, slot, @[ @1, @3.5, @4 ]) && Pose(host, slot, 2).timing.duration == 0.5);
  Settle(host);
  [host move:slot from:3.5 to:3];
  Settle(host);
  KFSlotsReconcile(host);
  assert(Times(host, slot, @[ @1, @3, @4 ]) && fabs(Pose(host, slot, 2).timing.duration - 1) < 1e-3);
  assert(fabs(Sample(host, slot, width, 3.5) - 50) < 0.1);
  Settle(host);
  [host.keyframes[@(slot)] removeObjectAtIndex:1];
  Settle(host);
  KFSlotsReconcile(host);
  assert(Times(host, slot, @[ @1, @4 ]) && Pose(host, slot, 1).timing.duration == 0);
  assert(Sample(host, slot, width, 3.99) == 0 && Sample(host, slot, width, 4) == 100);

  KFSlotControl *depth = Control(@"1:uDepth", 1, NO);
  UInt32 other = KFSlotKey(host, At(1), depth, @[ @0 ]);
  KFSlotKey(host, At(3), depth, @[ @100 ]);
  Settle(host);
  [host move:other from:3 to:5];
  [host move:other from:2.5 to:4];
  Settle(host);
  KFSlotsReconcile(host);
  assert(Times(host, other, @[ @1, @4.5, @5 ]) && Pose(host, other, 2).timing.duration == 0.5);
  Settle(host);
  [host.keyframes[@(other)] removeObjectAtIndex:2];
  Settle(host);
  KFSlotsReconcile(host);
  assert(Times(host, other, @[ @1 ]));
}

// The host undoes each of the lane's keyframe writes as a step of its own and
// an edit in the timeline as one, so undoing passes through the keyframes
// each step left: the lane takes every one as it is, writing nothing, and
// still follows an edit made after.
static void testUndoIsNotFought(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]);
  KFSlotKey(host, At(3), width, @[ @100 ]);
  Settle(host);
  NSArray<NSArray *> *saved = [[NSArray alloc] initWithArray:host.keyframes[@(slot)] copyItems:YES];
  assert(KFSlotDeleteKeypose(host, At(1), @"0:uWidth") && Times(host, slot, @[ @3 ]));
  Settle(host);
  [host.keyframes[@(slot)] insertObject:[saved[1] mutableCopy] atIndex:0];
  Settle(host);
  assert(!KFSlotsNeedReconcile(host) && Times(host, slot, @[ @2.5, @3 ]));
  [host.keyframes[@(slot)] insertObject:[saved[0] mutableCopy] atIndex:0];
  Settle(host);
  assert(!KFSlotsNeedReconcile(host) && Times(host, slot, @[ @1, @2.5, @3 ]));
  [host move:slot from:3 to:4];
  Settle(host);
  assert(KFSlotsNeedReconcile(host));
  KFSlotsReconcile(host);
  assert(Times(host, slot, @[ @1, @3.5, @4 ]));
  Settle(host);
  [host.keyframes[@(slot)] removeObjectAtIndex:1];
  Settle(host);
  assert(!KFSlotsNeedReconcile(host) && Times(host, slot, @[ @1, @4 ]));
  [host.keyframes[@(slot)] insertObject:[saved[1] mutableCopy] atIndex:1];
  Settle(host);
  assert(!KFSlotsNeedReconcile(host));
  [host move:slot from:4 to:3];
  Settle(host);
  assert(!KFSlotsNeedReconcile(host) && Times(host, slot, @[ @1, @2.5, @3 ]));
}

// A slot is freed once the renderer finds it without keyframes, in a count
// begun more than a second after the lane last wrote it: off the list,
// unnamed, hidden and empty. Slots the plugin no longer offers are hidden
// with their keyframes, and shown and named again when offered.
static void testFreeingAndFollowing(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO), *depth = Control(@"1:uDepth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]), other = KFSlotKey(host, At(1), depth, @[ @2 ]);
  [host.keyframes[@(slot)] removeAllObjects];
  // A count begun just after a write may not show it, so it is not taken.
  KFSlotsRecordKeyframes(host);
  assert(!KFSlotLostKeyframes(host, slot) && Sample(host, slot, width, 1) == 0);
  Settle(host);
  assert(KFSlotLostKeyframes(host, slot) && !KFSlotLostKeyframes(host, other));
  KFSlotRelease(host, At(1), slot);
  assert([host.values[@(List)] isEqualToString:@"32=1:uDepth"] && [host.names[@(slot)] isEqualToString:@""]);
  assert((host.flags[@(slot)].unsignedIntValue & kFxParameterFlag_HIDDEN) && [host.values[@(slot)] isEqual:[KFPose emptyPose]]);
  KFSlotsFollow(host, @{});
  assert((host.flags[@(other)].unsignedIntValue & kFxParameterFlag_HIDDEN) && Times(host, other, @[ @1 ]));
  KFSlotsFollow(host, @{@"1:uDepth" : @"Extrude Depth"});
  assert(!(host.flags[@(other)].unsignedIntValue & kFxParameterFlag_HIDDEN) && [host.names[@(other)] isEqualToString:@"Extrude Depth"]);
}

int main(void) {
  @autoreleasepool {
    testPosesAreSaved();
    testKeyingPlacesStarts();
    testSamplesEaseIntoKeyposes();
    testDeletingKeyposes();
    testFollowingTheTimeline();
    testUndoIsNotFought();
    testFreeingAndFollowing();
  }
  puts("SlotTests: poses saved, keyposes keyed with their starts placed, samples eased through MotionTiming, deletes, timeline edits followed and undos let be, slots freed and followed passed");
  return 0;
}
