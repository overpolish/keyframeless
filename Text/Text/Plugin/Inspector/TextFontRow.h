/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import InspectorControls;
@import PluginHost;

NS_ASSUME_NONNULL_BEGIN

// The inspector's Font row: InspectorControls' two pop-ups, bound to the
// Font Name parameter. It reads the parameter on every refresh tick, so Undo
// and changes from FCPXML show up, and writes a pick in one undo step.
@interface TextFontRow : ICFontRow <KFInspectorRefreshable>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock;
@end

NS_ASSUME_NONNULL_END
