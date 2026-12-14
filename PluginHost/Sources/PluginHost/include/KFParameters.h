/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#pragma once
#import <FxPlug/FxPlugSDK.h>

NS_ASSUME_NONNULL_BEGIN

// Registration shapes for parameters a plugin edits through its own inspector
// views rather than the host's controls.

// A full-width custom view with no value of its own, such as a row that edits
// other parameters. Not saved, so it never reaches a document or FCPXML.
BOOL KFAddCustomView(id<FxParameterCreationAPI_v5> api, UInt32 parameterID);

// A keyframed custom parameter drawn by the plugin's own full-width view,
// which the host keyframes natively, its keyframe controls on the view's own
// line. It has no name: a named one gets a line of the host's own, with the
// name and those controls, above the view (docs/host/inspector.md). The
// value's class adopts FxCustomParameterInterpolation_v2.
BOOL KFAddCustomUIParameter(id<FxParameterCreationAPI_v5> api, UInt32 parameterID,
                            NSObject<NSSecureCoding, NSCopying> *defaultValue);

// A string with no control of its own, saved with the document and edited
// through a custom view. String parameters are the type FCPXML can set without
// crashing the host (docs/host/parameters.md).
BOOL KFAddHiddenString(id<FxParameterCreationAPI_v5> api, NSString *name, UInt32 parameterID,
                       NSString *defaultValue);

// A whole number with no control of its own, from `minimum` to `maximum`,
// saved with the document and edited through a custom view, such as a choice
// among icon buttons. FCPXML sets it like any number parameter.
BOOL KFAddHiddenInt(id<FxParameterCreationAPI_v5> api, NSString *name, UInt32 parameterID, int defaultValue,
                    int minimum, int maximum);

NS_ASSUME_NONNULL_END
