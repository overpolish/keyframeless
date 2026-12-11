/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

#import "TextLayout.h"

NS_ASSUME_NONNULL_BEGIN

// Everything the render and the on-screen control need from the parameters at
// one time. The render runs where parameters cannot be read, so the plugin
// state carries it across as data.
@interface TextState : NSObject
// Reads the parameters at `time`; nil when the host cannot supply them.
+ (nullable instancetype)stateFromAPIManager:(id<PROAPIAccessing>)apiManager atTime:(CMTime)time;
+ (nullable instancetype)stateWithData:(NSData *)data;
- (instancetype)initWithText:(NSString *)text style:(TextStyle *)style placement:(TextPlacement)placement;
@property(nonatomic, readonly, copy) NSString *text;
@property(nonatomic, readonly) TextStyle *style;
@property(nonatomic, readonly) TextPlacement placement;
@property(nonatomic, readonly) NSData *data;
@end

NS_ASSUME_NONNULL_END
