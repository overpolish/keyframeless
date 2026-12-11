/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

#import "TextLayout.h"
#import "TextLook.h"

NS_ASSUME_NONNULL_BEGIN

// Where a frame falls in its clip, in seconds, and which of the look's
// motion phases the clip plays.
typedef struct {
  double elapsed, duration;
  TextMotionPlay play;
} TextTiming;

// A clip with no motion playing, as a still preview shows it.
static const TextTiming TextTimingStill = {0, 0, {NO, NO}};

// Everything the render and the on-screen control need from the parameters at
// one time. The render runs where parameters cannot be read, so the plugin
// state carries it across as data.
@interface TextState : NSObject
// Reads the parameters at `time`; nil when the host cannot supply them.
+ (nullable instancetype)stateFromAPIManager:(id<PROAPIAccessing>)apiManager atTime:(CMTime)time;
+ (nullable instancetype)stateWithData:(NSData *)data;
- (instancetype)initWithText:(NSString *)text
                       style:(TextStyle *)style
                   placement:(TextPlacement)placement
                        look:(TextLook *)look
                      timing:(TextTiming)timing;
@property(nonatomic, readonly, copy) NSString *text;
// The text as drawn: in capitals when the look sets them, as long as that
// keeps every character where it was, so carets still line up.
@property(nonatomic, readonly, copy) NSString *displayText;
@property(nonatomic, readonly) TextStyle *style;
@property(nonatomic, readonly) TextPlacement placement;
@property(nonatomic, readonly) TextLook *look;
@property(nonatomic, readonly) TextTiming timing;
@property(nonatomic, readonly) NSData *data;
@end

NS_ASSUME_NONNULL_END
