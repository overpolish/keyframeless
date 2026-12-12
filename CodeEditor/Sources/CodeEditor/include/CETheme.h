/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The editor's fixed GitHub-Dark palette. It is not appearance-adaptive: the
// editor is a solid dark box whatever the window around it, as an embedded
// code editor is.
NSColor *CEColour(uint32_t rgb);
NSColor *CEBackground(void);
NSColor *CEBorder(void);
NSColor *CEText(void);
NSColor *CEComment(void);
// Keywords and types.
NSColor *CEKeyword(void);
// Names the host provides and the shader's own uniforms.
NSColor *CEName(void);
NSColor *CEFunction(void);
NSColor *CENumber(void);
NSColor *CEString(void);
// A directive comment's kind, a structured annotation rather than code.
NSColor *CEDirective(void);
NSColor *CECaret(void);
NSColor *CESelection(void);
NSColor *CEError(void);

NS_ASSUME_NONNULL_END
