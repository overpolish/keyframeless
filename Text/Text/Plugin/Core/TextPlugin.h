/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

// A filter on a title's Title Background: the host hands it the picture under
// the title, the way an effect on an adjustment layer receives it, and it
// draws the text over that (TextRenderer.h). Its rows are custom inspector
// views.
@interface TextPlugin : NSObject <FxTileableEffect, FxCustomParameterViewHost_v2>
@end
