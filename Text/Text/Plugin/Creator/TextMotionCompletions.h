/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import CodeEditor;

NS_ASSUME_NONNULL_BEGIN

// What fits at a place in the Creator's Motion tab (TextCreatorMotion.h), for
// the word starting at `start` in `text`: inside a key, the keys of the object
// it is in, a phase's, a track's, a keyframe's, a wave's or a layer entry's;
// inside a value, the choices its key takes: properties, easings, wave shapes,
// or for a layer's track the controls of that layer that move, from
// `layerControls`, each layer's as [name, label] pairs back to front. Empty
// outside a string.
NSArray<CECompletion *> *TextMotionCompletionsAt(NSString *text, NSUInteger start,
                                                 NSArray<NSArray<NSArray<NSString *> *> *> *layerControls);

NS_ASSUME_NONNULL_END
