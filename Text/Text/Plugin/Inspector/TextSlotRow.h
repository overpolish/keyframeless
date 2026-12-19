/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import AppKit;

NS_ASSUME_NONNULL_BEGIN

// A Style slot's row (Core/TextStyleSlots.h), zero points tall: a shown slot
// keeps its Video Animation entry, which FCP gives only parameters it shows
// in the inspector, without anything showing there.
@interface TextSlotRow : NSView
@end

NS_ASSUME_NONNULL_END
