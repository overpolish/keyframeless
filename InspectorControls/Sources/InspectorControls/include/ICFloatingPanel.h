/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A rounded panel that opens beside an inspector row and stays where the user
// drags it: a header with a title and a close button, and the host's body
// below. It floats as a child window of the inspector's window, so it moves
// and hides with it, and it never takes the keyboard, so the host's shortcuts,
// Undo among them, keep working while it is open.
//
// Adapted from the archived KeyframelessKit's KKFloatingPanel, which Mirage's
// editors used in Final Cut Pro (docs/host/inspector.md).
@interface ICFloatingPanel : NSPanel
// `size` is the whole panel's, header included.
- (instancetype)initWithSize:(NSSize)size;
@property(nonatomic, copy) NSString *panelTitle;
// The host's content, laid out under the header and filling the rest.
@property(nonatomic, strong, nullable) NSView *bodyView;
// The strip the panel is dragged by.
@property(nonatomic, readonly) NSView *headerView;
@property(nonatomic, readonly) NSButton *closeButton;
// Shows the panel as a child of `parent`: at `rememberedTopLeft`, its top-left
// corner in screen space, when enough of it would land on a screen, otherwise
// beside `anchor`, a rect in screen space (ICFloatingPanelFrame).
- (void)showBesideRect:(NSRect)anchor ofWindow:(NSWindow *)parent rememberedTopLeft:(nullable NSValue *)rememberedTopLeft;
// Hides the panel and reports onClose; nothing when it is not showing.
- (void)closePanel;
@property(nonatomic, readonly, getter=isShowing) BOOL showing;
// A drag of the header moves the panel to the cursor, less where it was
// grabbed; onMoved gets the top-left corner where it settled.
- (void)beginDragAtScreenPoint:(NSPoint)point;
- (void)dragToScreenPoint:(NSPoint)point;
- (void)endDrag;
@property(nonatomic, copy, nullable) void (^onMoved)(NSPoint topLeft);
@property(nonatomic, copy, nullable) void (^onClose)(void);
// Escape closes the panel. Returns whether the key was taken.
- (BOOL)handleKeyDown:(NSEvent *)event;
@end

// Where a panel of `size` shows: with its top-left corner at
// `rememberedTopLeft` when at least 80 by 40 points of it land on one of
// `visibleFrames`, the screens' usable areas; otherwise level with `anchor`'s
// top and to its left, as the inspector sits at the right of the screen, or
// to its right when there is no room, and kept on the anchor's screen.
NSRect ICFloatingPanelFrame(NSSize size, NSRect anchor, NSValue *_Nullable rememberedTopLeft,
                            NSArray<NSValue *> *visibleFrames);

NS_ASSUME_NONNULL_END
