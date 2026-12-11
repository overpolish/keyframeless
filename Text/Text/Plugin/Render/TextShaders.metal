/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// The shared packages ship their shaders as source; including them here
// compiles them into this plugin's default library, which RSMetal loads.
#include "RenderSupport.metal"
#include "OnScreenControls.metal"
