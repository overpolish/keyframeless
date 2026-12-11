/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import OnScreenControls;

// The viewer control: a box around the text, from the same layout the render
// uses. Dragging the box moves it, and its handles scale and widen it, by
// writing the parameters, so a drag keyframes and undoes like any other edit.
// A double-click edits the text in place (TextOSC+Editing.m).
@interface TextOSC : OSCControl
@end
