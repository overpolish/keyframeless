/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import InspectorControls;
@import PluginHost;

NS_ASSUME_NONNULL_BEGIN

// The inspector's Style row: a palette button opening a floating panel for
// the clip's look, titled with its template's name, which reopens where the
// user last left it. The panel is empty for now.
@interface TextStyleRow : ICPanelRow <KFInspectorRefreshable>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock;
@end

NS_ASSUME_NONNULL_END
