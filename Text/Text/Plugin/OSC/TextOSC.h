/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

// The viewer control: a box around the text, from the same layout the render
// uses, that moves the text when dragged. It writes the Position parameter,
// so a drag keyframes and undoes like any other edit of it.
@interface TextOSC : NSObject <FxOnScreenControl_v4>
@end
