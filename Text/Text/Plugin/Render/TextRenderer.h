/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

NS_ASSUME_NONNULL_BEGIN

// Draws `text`, centred on `position` (see TextLayout.h), into one output tile
// on the GPU the host chose for it. Safe to call from the host's render
// threads at the same time.
BOOL TextRenderTile(NSString *text, CGPoint position, FxImageTile *destination, NSError **error);

NS_ASSUME_NONNULL_END
