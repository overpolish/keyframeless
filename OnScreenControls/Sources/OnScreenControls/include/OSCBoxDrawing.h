/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>

#import "OSCShaderTypes.h"

@class RSMetal;

NS_ASSUME_NONNULL_BEGIN

// Clears a control's texture and draws each box outline into it, one quad per
// box with the distance-field shader. With no shapes the control is only
// cleared. Waits for the GPU and returns whether the work completed.
BOOL OSCDrawBoxes(RSMetal *metal, id<MTLTexture> texture, const OSCBoxShape *_Nullable shapes, NSUInteger count);

NS_ASSUME_NONNULL_END
