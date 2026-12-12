/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A small search field styled like the inspector's value fields: no focus
// ring, the caret in the host's accent and selections in its selection
// colour, and the edit shortcuts the host's menu never passes to an
// inspector's field editor.
@interface ICSearchField : NSSearchField
@end

NS_ASSUME_NONNULL_END
