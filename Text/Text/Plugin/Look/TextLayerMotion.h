/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextMotion.h"

NS_ASSUME_NONNULL_BEGIN

// How a layer's controls move with the text (TextMotion.h): tracks of factors
// on the controls' values, each naming its control by uniform. In tracks are
// keyframes from the clip's start and out tracks keyframes finishing at its
// end; hold tracks are waves swinging the factor about 1, as strongly as the
// hold phase plays. A factor scales a number, a point's offset from the text
// box's centre, so 0 brings it to the centre, and a colour's opacity; ints and
// switches do not move. With no tracks every factor is 1.
//
// In JSON, on the layer: "motion": {"in": [TRACK], "hold": [TRACK], "out": [TRACK]},
// a TRACK being {"value": "uDepth", "keyframes": [...]} or, in hold,
// {"value": "uDepth", "wave": {...}}, as TextLookJSON.h gives them.
@interface TextLayerMotion : NSObject
- (instancetype)initWithIn:(NSArray<TextMotionTrack *> *)in
                      hold:(NSArray<TextMotionTrack *> *)hold
                       out:(NSArray<TextMotionTrack *> *)out;
+ (instancetype)none;
// Nil fields and tracks it cannot read are left out.
+ (instancetype)layerMotionWithJSONObject:(nullable id)object;
@property(nonatomic, readonly, copy) NSArray<TextMotionTrack *> *in, *hold, *out;
@property(nonatomic, readonly) BOOL isEmpty;
// How long its in and out tracks run: the longest of each.
@property(nonatomic, readonly) double inDuration, outDuration;
// The factor on control `name` `elapsed` seconds into a clip `duration` long,
// with the hold phase at `weight` (TextHoldWeight). Its in tracks play when
// `play.in`; words that come on as they are said play them each, from when
// they come on (inFactorForValue).
- (CGFloat)factorForValue:(NSString *)name
                       at:(double)elapsed
                 duration:(double)duration
                     play:(TextMotionPlay)play
                   weight:(CGFloat)weight;
// The factor the in tracks put on control `name`, `elapsed` seconds into them.
- (CGFloat)inFactorForValue:(NSString *)name at:(double)elapsed;
// Nil when it has no tracks.
@property(nonatomic, readonly, nullable) NSDictionary<NSString *, id> *JSONObject;
@end

NS_ASSUME_NONNULL_END
