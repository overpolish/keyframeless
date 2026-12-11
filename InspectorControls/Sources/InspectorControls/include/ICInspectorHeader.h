/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Inspector header with a logo and optional trailing controls. Without a
/// menu the settings button is hidden, and without any controls the logo is
/// centred, so the header is branding alone.
@interface ICInspectorHeader : NSView
- (instancetype)initWithLogo:(nullable NSImage *)logo;
- (instancetype)initWithLogo:(nullable NSImage *)logo
             accessoryButtons:(nullable NSArray<NSButton *> *)buttons
                 menuProvider:(nullable NSMenu *(^)(void))menuProvider;

@property(nonatomic, copy, nullable) NSArray<NSButton *> *accessoryButtons;
@property(nonatomic, copy, nullable) NSMenu *(^menuProvider)(void);
@property(nonatomic, readonly) NSButton *settingsButton;
@end

NS_ASSUME_NONNULL_END
