/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import InspectorControls;
@import PluginHost;

NS_ASSUME_NONNULL_BEGIN

@class TextStylePanel;

// The inspector's Style row: a palette button opening a floating panel for
// the clip's look, titled with its template's name, sized to its contents,
// which reopens where the user last left it, on the tab last chosen for the
// template. The panel shows what the template offers to adjust
// (TextStylePanel.h), read from the clip's Look parameter on every refresh
// tick while it is open, so Undo and other clips show up; a change rewrites
// that one value in the Look parameter in one undo step.
@interface TextStyleRow : ICPanelRow <KFInspectorRefreshable>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock;
@property(nonatomic, readonly) TextStylePanel *stylePanel;
@end

NS_ASSUME_NONNULL_END
