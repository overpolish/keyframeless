/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
@import PluginHost;

// A host holding Text's hidden parameters, with the action and undo APIs a
// custom view uses. It answers the parameter APIs with the string and number
// methods the rows call, without claiming the rest of those protocols.
// `refuseWrites` makes it turn down parameter writes, as a host may.
@interface InspectorHost : NSObject <PROAPIAccessing, FxCustomParameterActionAPI_v4, FxUndoAPI, FxKeyframeAPI_v3>
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, id> *values;
@property(nonatomic) BOOL refuseWrites;
@property(nonatomic) NSInteger actionDepth, undoDepth, writes, depthAtWrite, undoDepthAtWrite;
@property(nonatomic, copy) NSString *undoName;
// Slider maximums set through the dynamic parameter API, by parameter ID, and
// how many times one was set.
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *sliderMaximums;
@property(nonatomic) NSInteger rangeChanges;
// Flags set through the parameter setting API, by parameter ID.
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *flags;
// How many times the keyframe API was asked about keyframes, and how many of
// those from the main thread.
@property(atomic) NSInteger keyframeQueries, mainThreadKeyframeQueries;
// The playhead, one second in unless set.
@property(nonatomic) CMTime time;
// Keyframes by parameter ID: each a time in seconds and the number set
// there, in time order. A keyframed number reads as the last keyframe at or
// before the time, or the first, and a write at a keyframe's time sets it;
// one with no keyframes reads and writes `values`.
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSMutableArray<NSMutableArray<NSNumber *> *> *> *keyframes;
@end
