/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextMotion.h"

NS_ASSUME_NONNULL_BEGIN

// Reading and writing motion tracks for TextLookJSON.h's motion and a layer's
// (TextLayerMotion.h): the hold phase's tracks are waves, the others'
// keyframes, and a layer's tracks name a control's uniform instead of a
// pose's property.
NSArray<TextMotionTrack *> *TextValueTracksFromJSON(id _Nullable object, BOOL hold);
NSArray *TextTracksJSON(NSArray<TextMotionTrack *> *tracks);

NS_ASSUME_NONNULL_END
