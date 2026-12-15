/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import CodeEditor;

NS_ASSUME_NONNULL_BEGIN

// What the code editor knows of a Text layer's shader: the names the host
// gives it (TextShaderHost.h), coloured as built-ins; the directive kinds
// ShaderSupport reads, plus `#title`; and completions for those names, the
// directives and the GLSL functions shaders use most.
NSSet<NSString *> *TextShaderNames(void);
NSSet<NSString *> *TextShaderDirectiveKinds(void);
NSArray<CECompletion *> *TextShaderCompletions(void);
// What fits at `wordStart` in a shader's `text` by its place: inside a title's
// `symbol="`, SF Symbols that suit a layer's controls; nil elsewhere, for the
// completions above.
NSArray<CECompletion *> *_Nullable TextShaderCompletionsAt(NSString *text, NSUInteger wordStart);

NS_ASSUME_NONNULL_END
