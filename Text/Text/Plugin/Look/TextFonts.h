/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Makes the fonts the bundled templates use available to this process, once:
// every TrueType and OpenType file among the plugin's resources. They are
// registered for the process alone, so the host and other apps never see
// them. Their licences ship beside them.
void TextRegisterBundledFonts(void);

// The same for the fonts in `directory`, as the tests do.
void TextRegisterFontsInDirectory(NSURL *directory);

NS_ASSUME_NONNULL_END
