/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The host's own cursor `name` (LunaKit's LKCursor.plist and SRCursor.plist
// name them, such as ResizeLeftRightCursor), read from the Final Cut Pro or
// Motion installed,
// whose LunaKit framework carries the images and their hotspots; nil when
// neither is installed or the cursor is not found.
NSCursor *_Nullable ICHostCursor(NSString *name);

// The cursor for dragging an edge left or right: the host's, a vertical bar
// with an arrow either side, or AppKit's like it.
NSCursor *ICResizeLeftRightCursor(void);

// The cursor over a keyframe: the host's, as its timeline shows over one, a
// pointer with a keyframe diamond below it, or the arrow without a host.
NSCursor *ICKeyframeCursor(void);

NS_ASSUME_NONNULL_END
