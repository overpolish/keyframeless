/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The shadow a floating panel draws around itself: 8 points of blur, falling
// 4 points, along the panel's rounded rect, and cut away under the panel, as
// the glass lets what is under it through. It spans the panel's window, so the
// shadow has room past the panel's edges.
@interface ICPanelShadowView : NSView
// The panel's rect in this view and its corner radius.
- (void)shadePanel:(NSRect)panel cornerRadius:(CGFloat)radius;
@end

NS_ASSUME_NONNULL_END
