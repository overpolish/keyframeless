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
@interface TextCreatorPanel : NSView
- (instancetype)initWithModel:(TextCreatorModel *)model;
@property(nonatomic, copy, nullable) void (^onChange)(void);
@end

NS_ASSUME_NONNULL_END
