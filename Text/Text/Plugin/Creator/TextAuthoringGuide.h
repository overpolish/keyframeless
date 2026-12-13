/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextTemplate.h"

NS_ASSUME_NONNULL_BEGIN

// What the Creator's Copy for AI button puts on the clipboard, for asking an
// outside assistant to change a style: a few lines telling it what it writes
// and how to answer, `guide` (the hand-written authoring.md), every input and
// helper a shader is given and the directives it may use, from the same list
// the code editor completes (TextShaderVocabulary.h), so the two cannot drift,
// the bundled shaders with their controls, the code of those `style` uses as
// examples, `fonts` known to be there, and `style` in the exchange format
// (TextStyleExchange.h). The preamble is English prose addressed to a model.
NSString *TextAuthoringDocument(NSString *guide, TextTemplate *style, NSArray<NSString *> *fonts);

// authoring.md from the plug-in's resources; nil when the bundle has none.
NSString *_Nullable TextAuthoringGuideText(void);

NS_ASSUME_NONNULL_END
