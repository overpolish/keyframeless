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
// The playhead, one second in unless set.
@property(nonatomic) CMTime time;
// Keyframes of Said Word, a custom parameter, as the host keeps them: each a
// time in seconds and the word set there, in time order. Keyframed, it reads
// as the last keyframe at or before the time, or the first, and a value set
// at a time sets the keyframe there or adds one; with none it reads and
// writes `values`, as a number.
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSMutableArray<NSMutableArray<NSNumber *> *> *> *keyframes;
@end
