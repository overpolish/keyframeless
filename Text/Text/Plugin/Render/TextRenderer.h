/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

#import "TextState.h"

NS_ASSUME_NONNULL_BEGIN

// Draws the text the state describes into one output tile on the GPU the host
// chose for it, at whatever resolution the host renders, over `source`, the
// picture under the title that the host hands the plug-in on its Title
// Background, when there is one; without it, over nothing. Safe to call from
// the host's render threads at the same time.
BOOL TextRenderTile(TextState *state, FxImageTile *destination, FxImageTile *_Nullable source, NSError **error);

NS_ASSUME_NONNULL_END
