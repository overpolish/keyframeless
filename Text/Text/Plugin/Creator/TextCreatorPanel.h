/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

#import "TextCreatorModel.h"

NS_ASSUME_NONNULL_BEGIN

// The Creator's controls, top to bottom: the name, the type, each effect
// under its switch, and the motion. Every edit goes straight into the model
// and is reported, so the preview follows it.
// The panel's width in points, wide enough for InspectorControls' rows to
// keep their labels whole.
static const CGFloat TextCreatorPanelWidth = 380;

@interface TextCreatorPanel : NSView
- (instancetype)initWithModel:(TextCreatorModel *)model;
@property(nonatomic, copy, nullable) void (^onChange)(void);
// Asked to open a layer's shader in the code editor.
@property(nonatomic, copy, nullable) void (^onEditCode)(TextLayer *layer);
// Builds every row again from the model, as when a layer's controls change.
- (void)reload;
@end

NS_ASSUME_NONNULL_END
