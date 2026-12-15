/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "ICColorWell.h"
#import "ICValueTextField.h"
#import "ICFormRow.h"

NS_ASSUME_NONNULL_BEGIN

// A colour as a swatch and a hex field, "#rrggbb" or "#rrggbbaa", in sRGB. An
// unreadable entry puts the colour back. With `opensColorPanel` a click on
// the swatch opens the colour panel, each change reported as it is dragged
// (ICColorWell.h); off by default, as a host's remote window may not show it.
@interface ICColorRow : ICFormRow <NSTextFieldDelegate>
@property(nonatomic, copy) NSColor *color;
@property(nonatomic) BOOL opensColorPanel;
@property(nonatomic, readonly) ICColorWell *well;
@property(nonatomic, readonly) ICValueTextField *hexField;
@property(nonatomic, copy, nullable) void (^onChange)(NSColor *color);
@end

// The sRGB colour "#rrggbb" or "#rrggbbaa" names, in either case; nil for
// anything else. And the hex for a colour, with alpha.
NSColor *_Nullable ICColorFromHex(NSString *hex);
NSString *ICHexFromColor(NSColor *color);

NS_ASSUME_NONNULL_END
