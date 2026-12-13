/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "ICFloatingPanel.h"
#import "ICFormRow.h"

NS_ASSUME_NONNULL_BEGIN

// A labelled icon button, at the end of the inspector's content column, that
// opens and closes a floating panel (ICFloatingPanel.h) beside the row, the
// button showing on while it is open.
// The panel closes when the row leaves its window, as when the host shows
// another clip. Where the user last left the panel is the host's to keep:
// the row asks for it on each open and reports each move.
@interface ICPanelRow : ICFormRow
- (instancetype)initWithLabel:(NSString *)label symbolName:(NSString *)symbolName panelSize:(NSSize)size;
@property(nonatomic, readonly) NSButton *button;
@property(nonatomic, readonly) ICFloatingPanel *panel;
// The panel's remembered top-left corner in screen space, nil for none.
@property(nonatomic, copy, nullable) NSValue *_Nullable (^rememberedTopLeft)(void);
@property(nonatomic, copy, nullable) void (^onPanelMoved)(NSPoint topLeft);
// Called as the panel opens, for the host to fill in its title and body.
@property(nonatomic, copy, nullable) void (^onPanelOpen)(ICFloatingPanel *panel);
// Opens the panel when closed and closes it when open, as the button does.
- (void)togglePanel;
@end

NS_ASSUME_NONNULL_END
