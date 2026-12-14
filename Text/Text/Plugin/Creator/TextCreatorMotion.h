/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextCreatorModel.h"
#import "TextMotionPresets.h"

NS_ASSUME_NONNULL_BEGIN

// The style's motion as one JSON document for the Creator's Motion tab: the
// in, Word by Word, hold and out phases (TextLookJSON.h) and a "layers" list with an entry
// for each layer, back to front as the style lists them, naming the layer
// and holding its own tracks (TextLayerMotion.h).
NSString *TextCreatorMotionText(TextCreatorModel *model);
// Takes a document's motion into `model`. NO, leaving the model alone, with
// `problem` and the `line` it is on (from 1, 0 for none) when the text is not
// JSON or does not list one entry for each layer.
BOOL TextCreatorTakeMotion(NSString *text, TextCreatorModel *model, NSString *_Nullable *_Nonnull problem,
                           NSInteger *line);

// The model's phase of `kind`.
TextMotionPhase *TextCreatorPhase(TextCreatorModel *model, TextMotionPhaseKind kind);

NS_ASSUME_NONNULL_END
