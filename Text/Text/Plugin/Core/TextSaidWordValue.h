/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

NS_ASSUME_NONNULL_BEGIN

// Said Word's value as a custom parameter, so the host keyframes it natively
// beside the Said Word row: the number of the word being said (TextParameters.h).
// Between keyframes it holds the earlier keyframe's word until the next is
// reached, as words are said one at a time.
@interface TextSaidWordValue : NSObject <NSSecureCoding, NSCopying, FxCustomParameterInterpolation_v2>
+ (instancetype)valueWithWord:(int)word;
@property(nonatomic, readonly) int word;
@end

// The classes the host decodes custom parameter `parameterID` with. The
// plugin and its on-screen control must give the same answer, or a value one
// writes fails to decode in the other (docs/host/parameters.md). The rows'
// parameters hold no values of their own (KFAddCustomView).
NSSet<Class> *TextCustomParameterClasses(UInt32 parameterID);

NS_ASSUME_NONNULL_END
