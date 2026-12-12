/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A heading over an item in an ordered list, such as a layer in a stack: its
// title, with buttons at the trailing inset that move it towards the front
// or back and remove it, the move buttons disabled at either end.
@interface ICListItemHeading : NSView
- (instancetype)initWithTitle:(NSString *)title canMoveForward:(BOOL)forward canMoveBack:(BOOL)back;
@property(nonatomic, readonly) NSButton *forwardButton, *backButton, *removeButton;
@property(nonatomic, copy, nullable) void (^onMove)(BOOL forward);
@property(nonatomic, copy, nullable) void (^onRemove)(void);
@end

// A group's heading, in the inspector's heading type.
NSTextField *ICHeadingLabel(NSString *title);

NS_ASSUME_NONNULL_END
