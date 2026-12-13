/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#pragma once
#import <FxPlug/FxPlugSDK.h>

NS_ASSUME_NONNULL_BEGIN

// Runs `body` inside a host action opened for `sender`, with the host's
// current time. A custom inspector view has no host callback of its own, so
// every parameter read or write it makes needs one (docs/host/inspector.md).
// Returns NO when the host offers no action API or no numeric time, and
// otherwise what `body` returns.
BOOL KFInHostAction(id<PROAPIAccessing> manager, id sender, BOOL (^body)(CMTime time));

// KFInHostAction with the writes in one undo group named `undoName`, so the
// host's Undo reverses them together.
BOOL KFHostEdit(id<PROAPIAccessing> manager, id sender, NSString *undoName, BOOL (^body)(CMTime time));

// Asks the host to run `command`, such as its Undo or play and pause, inside a
// host action, after the current event is handled: for a plug-in window that
// has the keyboard, where the host's own shortcuts cannot reach
// (docs/host/inspector.md).
void KFPerformHostCommand(id<PROAPIAccessing> manager, id sender, FxCommand command);

NS_ASSUME_NONNULL_END
