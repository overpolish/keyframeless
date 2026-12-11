/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <FxPlug/FxPlugSDK.h>

NS_ASSUME_NONNULL_BEGIN

// Opens the Creator for the clip `manager` speaks for, in a window the host
// makes for the plugin (FxRemoteWindowAPI), starting from the clip's own
// style. Applying writes the style to the clip in one undo step; saving also
// adds it to the template library. A host keeps one window per plugin
// instance, so opening again brings back the same one with fresh content.
void TextOpenCreator(id<PROAPIAccessing> manager, id sender);

NS_ASSUME_NONNULL_END
