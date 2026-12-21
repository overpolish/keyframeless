/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Slots: keyframing a control claims a free slot and keys keyposes; samples
// move into keyposes through MotionTiming, switches without a transition, and
// keyposes moved or stretched in the host's timeline keep their transitions;
// deleting removes a keypose; emptied slots are freed and slots follow the
// plugin's controls.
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

// A keypose keeps its values and timing through saving; a damaged one reads
// as empty, and an unknown easing as Smooth.
static void testPosesAreSaved(void) {
  KFPose *keypose = [[KFPose keyposeWithValues:@[ @1, @2 ]] poseByReplacingTiming:[[KFPoseTiming alloc] initWithDuration:1.5 amount:2 speed:0.5 seed:7]];
  NSData *data = [NSKeyedArchiver archivedDataWithRootObject:keypose requiringSecureCoding:YES error:nil];
  assert([[NSKeyedUnarchiver unarchivedObjectOfClass:KFPose.class fromData:data error:nil] isEqual:keypose]);
  NSKeyedArchiver *damaged = [[NSKeyedArchiver alloc] initRequiringSecureCoding:YES];
  [damaged encodeObject:@[ @1, @"two" ] forKey:@"values"];
  [damaged encodeInteger:99 forKey:@"easing"];
  [damaged finishEncoding];
  KFPose *read = [[KFPose alloc] initWithCoder:[[NSKeyedUnarchiver alloc] initForReadingFromData:damaged.encodedData error:nil]];
  assert(read.empty && read.easing == MTEasingSmooth && read.timing.duration == 0.5);
}

// The first keyframe claims a slot, listed, named and shown, with a keypose.
// Each later value keys one keyframe: a new keypose easing in over half a
// second, or on a keypose, its values with its timing kept. A switch's
// keypose changes at once.
static void testKeyingKeysKeyposes(void) {
  SlotHost *host = Host();
  KFSlotControl *color = Control(@"1:uColor", 4, NO), *shown = Control(@"0:uShown", 1, YES);
  UInt32 slot = KFSlotKey(host, At(1), color, @[ @1, @0, @0, @1 ]);
  assert(slot == First && [host.values[@(List)] isEqualToString:@"31=1:uColor"] && [host.names[@(slot)] isEqualToString:@"1:uColor Name"]);
  assert(!(host.flags[@(slot)].unsignedIntValue & kFxParameterFlag_HIDDEN) && Times(host, slot, @[ @1 ]));
  assert(KFSlotKey(host, At(3), color, @[ @0, @0, @1, @1 ]) == slot && Times(host, slot, @[ @1, @3 ]));
  assert(Pose(host, slot, 1).timing.duration == 0.5 && Pose(host, slot, 1).easing == MTEasingSmooth);
  host.keyframes[@(slot)][1][1] = [Pose(host, slot, 1) poseByReplacingTiming:[[KFPoseTiming alloc] initWithDuration:1 amount:1 speed:1 seed:0]];
  Settle(host);
  assert(KFSlotKey(host, At(3), color, @[ @1, @1, @1, @1 ]) && Times(host, slot, @[ @1, @3 ]));
  assert([Pose(host, slot, 1).values isEqualToArray:(@[ @1, @1, @1, @1 ])] && Pose(host, slot, 1).timing.duration == 1);
  assert(KFSlotKey(host, At(3.2), color, @[ @0, @1, @0, @1 ]) && Times(host, slot, @[ @1, @3, @3.2 ]));
  UInt32 toggle = KFSlotKey(host, At(1), shown, @[ @0 ]);
  KFSlotKey(host, At(3), shown, @[ @1 ]);
  assert(Pose(host, toggle, 1).timing.duration == 0 && KFSlotHolding(host, @"0:uShown") == toggle);
}

// A sample holds until the transition, moves into the keypose by its easing
// and holds after, and before the first; a switch changes at its keypose,
// even one holding a transition.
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
  assert(Sample(host, toggle, shown, 2.99) == 0 && Sample(host, toggle, shown, 3) == 1);
  host.keyframes[@(toggle)][1][1] = [Pose(host, toggle, 1) poseByReplacingTiming:[KFPoseTiming defaultTiming]];
  Settle(host);
  assert(Sample(host, toggle, shown, 2.9) == 0 && Sample(host, toggle, shown, 3) == 1);
  NSDictionary<NSString *, NSArray<KFKeypose *> *> *keyposes = KFSlotsKeyposes(host);
  assert(keyposes[@"0:uWidth"].count == 2 && fabs(keyposes[@"0:uWidth"][1].time - 3) < 1e-3);
}

// Moving a keypose in the host's timeline, or stretching them all as
// trimming a title does, keeps each transition's length; nothing is written.
static void testTimelineEditsKeepTransitions(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]);
  KFSlotKey(host, At(3), width, @[ @100 ]);
  Settle(host);
  [host move:slot from:3 to:4];
  Settle(host);
  assert(Sample(host, slot, width, 3.4) == 0 && fabs(Sample(host, slot, width, 3.75) - 50) < 1e-6 && Times(host, slot, @[ @1, @4 ]));
  [host move:slot from:4 to:8];
  [host move:slot from:1 to:2];
  Settle(host);
  assert(Sample(host, slot, width, 7.4) == 0 && fabs(Sample(host, slot, width, 7.75) - 50) < 1e-6 && Times(host, slot, @[ @2, @8 ]));
}

// A keypose's timing changes at its own time, within half a frame, in one
// write that keeps every keyframe in place; there is nothing to change
// between keyposes or when the change leaves it as it was.
static void testChangingKeyposes(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]);
  KFSlotKey(host, At(3), width, @[ @100 ]);
  KFPose * (^linear)(KFPose *) = ^(KFPose *keypose) {
    return [keypose poseByReplacingEasing:MTEasingLinear];
  };
  assert(!KFSlotChangeKeypose(host, At(2), @"0:uWidth", linear));
  assert(KFSlotChangeKeypose(host, At(3.01), @"0:uWidth", linear) && Times(host, slot, @[ @1, @3 ]));
  assert(Pose(host, slot, 1).easing == MTEasingLinear && [Pose(host, slot, 1).values isEqualToArray:@[ @100 ]]);
  assert(fabs(Sample(host, slot, width, 2.625) - 25) < 1e-6);
  assert(!KFSlotChangeKeypose(host, At(3), @"0:uWidth", linear));
}

// The last keypose's Added Motion plays during the hold until the clip's last
// frame, where it settles; with none the value holds.
static void testLastKeyposeMovesUntilTheClipEnds(void) {
  SlotHost *host = Host();
  host.clipStart = 100;
  KFSlotControl *width = Control(@"0:uWidth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(101), width, @[ @0 ]);
  KFSlotKey(host, At(103), width, @[ @100 ]);
  assert(Sample(host, slot, width, 106) == 100);
  KFSlotChangeKeypose(host, At(103), @"0:uWidth", ^(KFPose *keypose) {
    return [keypose poseByReplacingAddedMotion:MTAddedMotionWave];
  });
  double moving = 0;
  for (double t = 104; t < 109; t += 0.1) moving = fmax(moving, fabs(Sample(host, slot, width, t) - 100));
  assert(moving > 1 && fabs(Sample(host, slot, width, 110 - 1.0 / 30) - 100) < 1e-6);
}

// The largest swing from `centre` between `from` and `to` seconds.
static double Peak(SlotHost *host, UInt32 slot, KFSlotControl *control, double centre, double from, double to) {
  double peak = 0;
  for (double t = from; t <= to; t += 0.01) peak = fmax(peak, fabs(Sample(host, slot, control, t) - centre));
  return peak;
}

// A keypose's Added Motion swings by its amount's share of the control's
// range, Medium five percent, and its seed sets the motion's phases.
static void testMotionFollowsTheKeyposeTiming(void) {
  SlotHost *host = Host();
  host.clipDuration = 20;
  KFSlotControl *width = [[KFSlotControl alloc] initWithKey:@"0:uWidth" name:@"Width" componentCount:1 switch:NO lower:@[ @0 ] upper:@[ @200 ]];
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @50 ]);
  KFSlotKey(host, At(3), width, @[ @100 ]);
  KFSlotChangeKeypose(host, At(3), @"0:uWidth", ^(KFPose *keypose) {
    return [keypose poseByReplacingAddedMotion:MTAddedMotionWave];
  });
  double medium = Peak(host, slot, width, 100, 4, 12);
  assert(medium > 9.8 && medium <= 10 + 1e-6);
  double before = Sample(host, slot, width, 5.3);
  KFSlotChangeKeypose(host, At(3), @"0:uWidth", ^(KFPose *keypose) {
    return [keypose poseByReplacingTiming:[keypose.timing timingByReplacingSeed:99]];
  });
  assert(fabs(Sample(host, slot, width, 5.3) - before) > 1e-3);
  KFSlotChangeKeypose(host, At(3), @"0:uWidth", ^(KFPose *keypose) {
    return [keypose poseByReplacingTiming:[keypose.timing timingByReplacingAmount:2]];
  });
  double strong = Peak(host, slot, width, 100, 4, 12);
  assert(strong > 19.6 && strong <= 20 + 1e-6);
}

// A keypose's easing strength reaches the samples: a strong Ease In passes
// the value it arrives at, then settles on it.
static void testStrengthReachesTheSamples(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]);
  KFSlotKey(host, At(3), width, @[ @100 ]);
  KFSlotChangeKeypose(host, At(3), @"0:uWidth", ^(KFPose *keypose) {
    return [[keypose poseByReplacingEasing:MTEasingSlowEnd] poseByReplacingEasingStrength:MTEasingStrengthStrong];
  });
  double peak = 0;
  for (double t = 2.5; t <= 3; t += 0.005) peak = fmax(peak, Sample(host, slot, width, t));
  assert(peak > 102 && Sample(host, slot, width, 3) == 100);
}

// A keypose moves with its pose, its transition keeping its length, and may
// pass its neighbours; nothing moves onto another keypose or from where none
// is.
static void testMovingKeyposes(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]);
  KFSlotKey(host, At(3), width, @[ @100 ]);
  KFSlotKey(host, At(5), width, @[ @50 ]);
  KFSlotChangeKeypose(host, At(3), @"0:uWidth", ^(KFPose *keypose) {
    return [keypose poseByReplacingTiming:[keypose.timing timingByReplacingDuration:1]];
  });
  assert(KFSlotMoveKeypose(host, At(3), At(4), @"0:uWidth") && Times(host, slot, @[ @1, @4, @5 ]));
  assert(Pose(host, slot, 1).timing.duration == 1 && [Pose(host, slot, 1).values isEqualToArray:@[ @100 ]]);
  assert(Sample(host, slot, width, 2.9) == 0 && fabs(Sample(host, slot, width, 3.5) - 50) < 1e-6);
  assert(KFSlotMoveKeypose(host, At(4.01), At(6), @"0:uWidth") && Times(host, slot, @[ @1, @5, @6 ]));
  assert([Pose(host, slot, 2).values isEqualToArray:@[ @100 ]] && Sample(host, slot, width, 6) == 100);
  assert(!KFSlotMoveKeypose(host, At(6), At(5), @"0:uWidth") && !KFSlotMoveKeypose(host, At(2), At(2.5), @"0:uWidth"));
  assert(Times(host, slot, @[ @1, @5, @6 ]));
}

// Deleting removes the keypose at the playhead, within half a frame, and
// nothing between keyposes.
static void testDeletingKeyposes(void) {
  SlotHost *host = Host();
  KFSlotControl *width = Control(@"0:uWidth", 1, NO);
  UInt32 slot = KFSlotKey(host, At(1), width, @[ @0 ]);
  KFSlotKey(host, At(3), width, @[ @50 ]);
  KFSlotKey(host, At(5), width, @[ @100 ]);
  assert(!KFSlotDeleteKeypose(host, At(2), @"0:uWidth") && Times(host, slot, @[ @1, @3, @5 ]));
  assert(KFSlotDeleteKeypose(host, At(3.01), @"0:uWidth") && Times(host, slot, @[ @1, @5 ]));
  assert(KFSlotDeleteKeypose(host, At(1), @"0:uWidth") && Times(host, slot, @[ @5 ]));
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
    testKeyingKeysKeyposes();
    testSamplesEaseIntoKeyposes();
    testTimelineEditsKeepTransitions();
    testChangingKeyposes();
    testLastKeyposeMovesUntilTheClipEnds();
    testMotionFollowsTheKeyposeTiming();
    testMovingKeyposes();
    testStrengthReachesTheSamples();
    testDeletingKeyposes();
    testFreeingAndFollowing();
  }
  puts("SlotTests: poses saved, keyposes keyed, samples eased through MotionTiming, transitions kept through timeline edits, keyposes changed, the last moving until the clip ends, motion sized by the range and seeded, keyposes moved, strengths sampled, deletes, slots freed and followed passed");
  return 0;
}
