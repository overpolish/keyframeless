/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

#import "TextTemplate.h"

NS_ASSUME_NONNULL_BEGIN

// The clip's style at `time` as a template named `name` with `number`, for
// the Creator to start from and save. Nil when the host cannot supply the
// parameters. Call inside a host action.
TextTemplate *_Nullable TextTemplateOfClip(id<PROAPIAccessing> manager, CMTime time, NSString *identifier,
                                           NSInteger number, NSString *name);

// Writes `textTemplate`'s style to the clip at `time`: font, colour,
// alignment, anchor, line spacing at the clip's own Size, tracking, look and
// template number. Text, Size, Width and Position stay the clip's. Call inside
// a host action; returns whether every write took.
BOOL TextWriteTemplate(TextTemplate *textTemplate, id<PROAPIAccessing> manager, CMTime time);

NS_ASSUME_NONNULL_END
