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
// and hides with it. It opens without the keyboard and takes it once clicked,
// so its fields can be typed in and Escape closes it; while it has it, the
// host's Undo, Redo and play-and-pause shortcuts go to the host through
// onUndo, onRedo and onTogglePlayback, as they could not reach it otherwise.
//
// Adapted from the archived KeyframelessKit's KKFloatingPanel, which Mirage's
// editors used in Final Cut Pro (docs/host/inspector.md).
// How long an animated resize takes, in seconds.
static const NSTimeInterval ICFloatingPanelResize = 0.2;

@interface ICFloatingPanel : NSPanel
// `size` is the whole panel's, header included. The window is larger, with
// room around the panel for the shadow it draws itself.
- (instancetype)initWithSize:(NSSize)size;
// The panel's rect in screen space, without the shadow around it; what
// placement, sizing, dragging and onMoved measure.
@property(nonatomic, readonly) NSRect panelFrame;
@property(nonatomic, copy) NSString *panelTitle;
// The host's content, laid out under the header and filling the rest.
@property(nonatomic, strong, nullable) NSView *bodyView;
// Resizes the panel to show a body of `size` under its header, keeping its
// top-left corner where it is, as a panel sized to its content does; while
// it shows, `animated` eases it there over ICFloatingPanelResize unless the
// user has asked for reduced motion.
- (void)setBodySize:(NSSize)size animated:(BOOL)animated;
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
@property(nonatomic, copy, nullable) void (^onMoved)(NSPoint topLeft);
@property(nonatomic, copy, nullable) void (^onClose)(void);
// A key pressed in the panel: Escape closes it, Command-Z and
// Shift-Command-Z call onUndo and onRedo, and Space, outside a text field,
// onTogglePlayback. Returns whether the key was taken.
- (BOOL)handleKeyDown:(NSEvent *)event;
@property(nonatomic, copy, nullable) void (^onUndo)(void);
@property(nonatomic, copy, nullable) void (^onRedo)(void);
@property(nonatomic, copy, nullable) void (^onTogglePlayback)(void);
@end

// A drag of the header moves the panel to the cursor, less where it was
// grabbed; onMoved gets the top-left corner where it settled.
@interface ICFloatingPanel (Drag)
- (void)beginDragAtScreenPoint:(NSPoint)point;
- (void)dragToScreenPoint:(NSPoint)point;
- (void)endDrag;
@end

// Where a panel of `size` shows: with its top-left corner at
// `rememberedTopLeft` when at least 80 by 40 points of it land on one of
// `visibleFrames`, the screens' usable areas; otherwise level with `anchor`'s
// top and to its left, as the inspector sits at the right of the screen, or
// to its right when there is no room, and kept on the anchor's screen.
NSRect ICFloatingPanelFrame(NSSize size, NSRect anchor, NSValue *_Nullable rememberedTopLeft,
                            NSArray<NSValue *> *visibleFrames);

NS_ASSUME_NONNULL_END
