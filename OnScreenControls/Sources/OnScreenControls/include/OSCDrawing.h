/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Metal/Metal.h>

#import "OSCShaderTypes.h"

@class RSMetal;

NS_ASSUME_NONNULL_BEGIN

// Clears a control's texture and draws each box outline into it, then each
// handle over the outlines, then each filled shape, such as a caret or a
// selection, on top, one quad per shape with the distance-field shaders. With
// no shapes the control is only cleared. Waits for the GPU and returns
// whether the work completed.
BOOL OSCDrawControls(RSMetal *metal, id<MTLTexture> texture, const OSCBoxShape *_Nullable boxes, NSUInteger boxCount,
                     const OSCHandleShape *_Nullable handles, NSUInteger handleCount,
                     const OSCFillShape *_Nullable fills, NSUInteger fillCount);

NS_ASSUME_NONNULL_END
