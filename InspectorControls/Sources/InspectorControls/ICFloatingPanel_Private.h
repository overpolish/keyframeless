/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "ICFloatingPanel.h"

NS_ASSUME_NONNULL_BEGIN

// Room around the panel for the shadow it draws itself, deepest below, where
// the shadow falls, enough for its blur and offset (ICPanelShadowView).
static const NSEdgeInsets ICPanelShadowInsets = {14, 20, 26, 20};

// The cursor in screen space from an event (ICFloatingPanel+Drag.m).
NSPoint ICCursorScreenPoint(NSEvent *event);

@interface ICFloatingPanel ()
// Where the press took the panel, from its corner, while it is dragged, and
// the monitors that follow the drag.
@property(nonatomic) NSPoint dragGrab;
@property(nonatomic) BOOL dragging;
@property(nonatomic, nullable) id dragLocalMonitor, dragGlobalMonitor;
- (void)layOutContent;
@end

@interface ICFloatingPanel (DragEnding)
// Ends a drag without reporting where the panel settled.
- (void)endDragQuietly;
@end

NS_ASSUME_NONNULL_END
