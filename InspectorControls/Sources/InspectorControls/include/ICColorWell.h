/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A colour swatch over a checkerboard, so transparency shows. With
// `opensColorPanel`, a click opens the shared colour panel as a child of the
// swatch's window, with opacity, and reports each change while it is dragged
// through onChange; the panel lets go of the swatch when another takes it
// over or the swatch leaves its window. A host's remote window may not show
// the panel, so it is off by default.
//
// Adapted from the archived KeyframelessKit's KKColorWellView, which Mirage's
// editors used in Final Cut Pro.
@interface ICColorWell : NSView
@property(nonatomic, copy) NSColor *color;
@property(nonatomic) BOOL opensColorPanel;
@property(nonatomic, copy, nullable) void (^onChange)(NSColor *color);
// Whether the colour panel is open on this swatch.
@property(nonatomic, readonly, getter=isEditing) BOOL editing;
@end

NS_ASSUME_NONNULL_END
