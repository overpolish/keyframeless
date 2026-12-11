/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

// A generator: it has no image input and draws its whole output itself. Its
// font row is a custom inspector view.
@interface TextPlugin : NSObject <FxTileableEffect, FxCustomParameterViewHost_v2>
@end
