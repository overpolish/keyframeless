/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

#import "TextStyle.h"

NS_ASSUME_NONNULL_BEGIN

// The Creator panel's rows: a label in the inspector's type on the left and
// one control on the right, one inspector row high, in the same columns as
// InspectorControls' own rows at this width. Each reports a change through
// its block; setting a value shows it without reporting.

static const CGFloat TextCreatorRowWidth = 380;

@interface TextCreatorSlider : NSView
- (instancetype)initWithLabel:(NSString *)label minimum:(double)minimum maximum:(double)maximum format:(NSString *)format;
@property(nonatomic) double value;
@property(nonatomic, copy, nullable) void (^onChange)(double value);
@end

// A swatch and a hex field, "#rrggbb" or "#rrggbbaa", rather than the colour
// panel, which a host's remote window may not show.
@interface TextCreatorColour : NSView <NSTextFieldDelegate>
- (instancetype)initWithLabel:(NSString *)label;
@property(nonatomic) TextColour colour;
@property(nonatomic, copy, nullable) void (^onChange)(TextColour colour);
@end

@interface TextCreatorPopUp : NSView
- (instancetype)initWithLabel:(NSString *)label items:(NSArray<NSString *> *)items;
// A title the items lack shows as an extra item, as a custom motion does.
@property(nonatomic, copy) NSString *selection;
@property(nonatomic, copy, nullable) void (^onChange)(NSString *selection);
@end

// A section's heading with the switch that turns the section on.
@interface TextCreatorSwitch : NSView
- (instancetype)initWithTitle:(NSString *)title;
@property(nonatomic) BOOL on;
@property(nonatomic, copy, nullable) void (^onChange)(BOOL on);
@end

// A layer's heading in the Creator's stack: its kind, with buttons that move
// it towards the front or back and remove it.
@interface TextCreatorLayerHeading : NSView
- (instancetype)initWithTitle:(NSString *)title canMoveForward:(BOOL)forward canMoveBack:(BOOL)back;
@property(nonatomic, copy, nullable) void (^onMove)(BOOL forward);
@property(nonatomic, copy, nullable) void (^onRemove)(void);
@end

// A section's heading alone.
NSTextField *TextCreatorHeading(NSString *title);

NS_ASSUME_NONNULL_END
