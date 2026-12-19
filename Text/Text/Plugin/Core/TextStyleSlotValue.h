/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>
#import <simd/simd.h>

NS_ASSUME_NONNULL_BEGIN

// A Style slot's value (TextStyleSlots.h): the control it animates, by
// TextStyleControlKey, and the control's value there, as its shader receives
// it. Between keyframes the host holds the earlier value; the renderer
// interpolates them itself.
@interface TextStyleSlotValue : NSObject <NSSecureCoding, NSCopying, FxCustomParameterInterpolation_v2>
+ (instancetype)emptyValue;
+ (instancetype)valueWithControl:(NSString *)control value:(simd_float4)value;
// Empty for a slot no control holds.
@property(nonatomic, readonly, copy) NSString *control;
@property(nonatomic, readonly) simd_float4 value;
@end

// A control's key: its layer's place in the look's stack and its uniform.
NSString *TextStyleControlKey(NSUInteger layerIndex, NSString *uniform);

NS_ASSUME_NONNULL_END
