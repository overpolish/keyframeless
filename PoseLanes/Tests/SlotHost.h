/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import <FxPlug/FxPlugSDK.h>

// A host holding a plugin's slots: string and custom values by parameter ID,
// flags and names set at run time, and custom parameters' keyframes as the
// host keeps them. Keyframed, a parameter reads as the last keyframe at or
// before the time, or the first, and a value set at a time sets the keyframe
// there or adds one; with none it reads and writes `values`. `refuseWrites`
// makes it turn writes down, as a host may.
@interface SlotHost : NSObject <PROAPIAccessing>
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, id> *values;
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *flags;
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSString *> *names;
// Each keyframe a mutable pair: its time in seconds and its value.
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSMutableArray<NSMutableArray *> *> *keyframes;
@property(nonatomic) BOOL refuseWrites;
// The clip on the media clock keyframes sit on, from 0 for 10 seconds unless
// set.
@property(nonatomic) double clipStart, clipDuration;
// Moves the keyframe at `from` seconds to `to`, as a drag in the timeline does.
- (void)move:(UInt32)parameter from:(double)from to:(double)to;
// Keyframe times of `parameter`, in order.
- (NSArray<NSNumber *> *)timesOf:(UInt32)parameter;
@end
