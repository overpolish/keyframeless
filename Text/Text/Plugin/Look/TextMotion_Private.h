/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextMotion.h"

NS_ASSUME_NONNULL_BEGIN

// How long `tracks` run: the longest.
double TextTracksDuration(NSArray<TextMotionTrack *> *tracks);
// `tracks`' keyframes at `time`, each setting its own property.
TextPose TextPoseOfTracks(NSArray<TextMotionTrack *> *tracks, double time);
// `tracks`' waves at `weight` for piece `word`, swinging about rest.
TextPose TextPoseOfWaves(NSArray<TextMotionTrack *> *tracks, double time, NSUInteger word, CGFloat weight);

NS_ASSUME_NONNULL_END
