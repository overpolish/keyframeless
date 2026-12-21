/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
@import PluginHost;

// A host holding Text's hidden parameters, with the action and undo APIs a
// custom view uses. It answers the parameter APIs with the string and number
// methods the rows call, without claiming the rest of those protocols.
// `refuseWrites` makes it turn down parameter writes, as a host may.
@interface InspectorHost : NSObject <PROAPIAccessing, FxCustomParameterActionAPI_v4, FxUndoAPI>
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
// Names set through the dynamic parameter API, by parameter ID.
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSString *> *names;
// The playhead, one second in unless set.
@property(nonatomic) CMTime time;
// Keyframes of custom parameters as the host keeps them: each a time in
// seconds and the value set there, in time order; Said Word's values are its
// words, as numbers. Keyframed, a parameter reads as the last keyframe at or
// before the time, or the first, and a value set at a time sets the keyframe
// there or adds one; with none it reads and writes `values`. The keyframe API
// lists them, adds one with the value held at its time, and counts its calls.
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSMutableArray<NSMutableArray *> *> *keyframes;
@property(nonatomic) NSInteger keyframeCalls;
// A colour is stored as four numbers and a point as two. The timing API's
// frame is a thirtieth of a second, and its clip runs from
// 0 for 10 seconds.
@end
