/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#import "KFParameters.h"

BOOL KFAddCustomView(id<FxParameterCreationAPI_v5> api, UInt32 parameterID) {
  return [api addCustomParameterWithName:@""
                             parameterID:parameterID
                            defaultValue:@0
                          parameterFlags:kFxParameterFlag_CUSTOM_UI | kFxParameterFlag_USE_FULL_VIEW_WIDTH |
                                         kFxParameterFlag_NOT_ANIMATABLE | kFxParameterFlag_DONT_SAVE];
}

BOOL KFAddCustomUIParameter(id<FxParameterCreationAPI_v5> api, UInt32 parameterID,
                            NSObject<NSSecureCoding, NSCopying> *defaultValue) {
  return [api addCustomParameterWithName:@""
                             parameterID:parameterID
                            defaultValue:defaultValue
                          parameterFlags:kFxParameterFlag_CUSTOM_UI | kFxParameterFlag_USE_FULL_VIEW_WIDTH];
}

BOOL KFAddHiddenString(id<FxParameterCreationAPI_v5> api, NSString *name, UInt32 parameterID,
                       NSString *defaultValue) {
  return [api addStringParameterWithName:name
                             parameterID:parameterID
                            defaultValue:defaultValue
                          parameterFlags:kFxParameterFlag_HIDDEN];
}

BOOL KFAddHiddenInt(id<FxParameterCreationAPI_v5> api, NSString *name, UInt32 parameterID, int defaultValue,
                    int minimum, int maximum) {
  return [api addIntSliderWithName:name
                       parameterID:parameterID
                      defaultValue:defaultValue
                      parameterMin:minimum
                      parameterMax:maximum
                         sliderMin:minimum
                         sliderMax:maximum
                             delta:1
                    parameterFlags:kFxParameterFlag_HIDDEN];
}
