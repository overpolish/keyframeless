/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// The palette is Legacy's KKCodeTheme, GitHub Dark.

#import "CETheme.h"

NSColor *CEColour(uint32_t rgb) {
  return [NSColor colorWithSRGBRed:(rgb >> 16 & 0xff) / 255.0 green:(rgb >> 8 & 0xff) / 255.0 blue:(rgb & 0xff) / 255.0 alpha:1];
}

NSColor *CEBackground(void) { return CEColour(0x0d1117); }
NSColor *CEBorder(void) { return CEColour(0x30363d); }
NSColor *CEText(void) { return CEColour(0xe6edf3); }
NSColor *CEComment(void) { return CEColour(0x8b949e); }
NSColor *CEKeyword(void) { return CEColour(0xff7b72); }
NSColor *CEName(void) { return CEColour(0xffa657); }
NSColor *CEFunction(void) { return CEColour(0xd2a8ff); }
NSColor *CENumber(void) { return CEColour(0x79c0ff); }
NSColor *CEString(void) { return CEColour(0xa5d6ff); }
NSColor *CEDirective(void) { return CEColour(0x7ee787); }
NSColor *CECaret(void) { return CEColour(0x58a6ff); }
NSColor *CESelection(void) { return CEColour(0x264f78); }
NSColor *CEError(void) { return CEColour(0xf85149); }
