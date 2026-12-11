/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

#import "TextCreatorModel.h"

NS_ASSUME_NONNULL_BEGIN

// The Creator's window content: a preview of the clip's text in the style
// being made, which can play its motion, beside the controls, with buttons
// to apply the style to the clip and to save it as a template. The preview
// is drawn by the render's own masks, so it shows what the clip will.
@interface TextCreatorView : NSView
- (instancetype)initWithModel:(TextCreatorModel *)model sampleText:(NSString *)text typeSize:(CGFloat)size;
@property(nonatomic, copy, nullable) void (^onApply)(TextTemplate *style);
// Saving names a new template and applies it.
@property(nonatomic, copy, nullable) void (^onSave)(TextTemplate *style);
// Shows the outcome of the last apply or save under the buttons.
- (void)showStatus:(NSString *)status;
@end

// The window's size in points.
static const NSSize TextCreatorWindowSize = {960, 560};

NS_ASSUME_NONNULL_END
