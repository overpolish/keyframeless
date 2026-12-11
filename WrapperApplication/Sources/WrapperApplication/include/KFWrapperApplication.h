/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Cocoa/Cocoa.h>

// Runs a plugin's wrapper application: the bundle PlugInKit registers the
// plugin from, whose only window is the uninstaller. The interface is built in
// code, so there is no main nib, and the delegate is installed before the run
// loop starts. Call it from the wrapper target's main().
FOUNDATION_EXPORT int KFWrapperApplicationMain(void);
