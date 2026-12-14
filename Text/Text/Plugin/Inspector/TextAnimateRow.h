/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import InspectorControls;
@import PluginHost;

NS_ASSUME_NONNULL_BEGIN

// The inspector's Animate row: In and Out switches bound to the hidden Animate
// In and Animate Out parameters. It reads them on every refresh tick, so Undo
// and FCPXML show up, and writes a flip in one undo step.
@interface TextAnimateRow : ICToggleRow <KFInspectorRefreshable>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock;
@end

NS_ASSUME_NONNULL_END
