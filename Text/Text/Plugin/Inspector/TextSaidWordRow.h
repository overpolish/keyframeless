/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import InspectorControls;
@import PluginHost;

NS_ASSUME_NONNULL_BEGIN

// The Said Word parameter's own inspector view (TextParameters.h): Auto and a
// pill for each word of the clip's text. Said Word is a custom parameter the
// host keyframes natively, with its own keyframe controls in the gutter
// beside this view.
//
// On each refresh tick the pill of the word said at the playhead lights, Auto
// at 0. Picking a word sets it at the playhead in one undo step, and the host
// keyframes it there when Said Word is keyframed, or sets the whole clip's
// word when it is not, as it does for any parameter; Auto sets 0, pacing the
// words evenly where nothing is keyframed. The row dims while the clip's look
// ignores which word is said.
@interface TextSaidWordRow : ICPillStripRow <KFInspectorRefreshable>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock;
@end

NS_ASSUME_NONNULL_END
