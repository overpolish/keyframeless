/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import InspectorControls;
@import PluginHost;

NS_ASSUME_NONNULL_BEGIN

// The inspector's Alignment row: icon buttons for left, centre and right, and
// for anchoring the top, middle or bottom of the box at Position, bound to the
// hidden Alignment and Anchor parameters. It reads them on every refresh tick
// and writes a pick in one undo step.
@interface TextAlignmentRow : ICChoiceRow <KFInspectorRefreshable>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock;
@end

NS_ASSUME_NONNULL_END
