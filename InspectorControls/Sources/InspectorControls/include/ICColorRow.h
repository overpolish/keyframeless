/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "ICFormRow.h"

NS_ASSUME_NONNULL_BEGIN

// A colour as a swatch and a hex field, "#rrggbb" or "#rrggbbaa", in sRGB.
// It stands in for a colour well, whose panel a host's remote window may not
// show. An unreadable entry puts the colour back.
@interface ICColorRow : ICFormRow <NSTextFieldDelegate>
@property(nonatomic, copy) NSColor *color;
@property(nonatomic, readonly) NSTextField *hexField;
@property(nonatomic, copy, nullable) void (^onChange)(NSColor *color);
@end

// The sRGB colour "#rrggbb" or "#rrggbbaa" names, in either case; nil for
// anything else. And the hex for a colour, with alpha.
NSColor *_Nullable ICColorFromHex(NSString *hex);
NSString *ICHexFromColor(NSColor *color);

NS_ASSUME_NONNULL_END
