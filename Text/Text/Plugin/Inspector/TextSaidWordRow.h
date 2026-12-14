/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import InspectorControls;
@import PluginHost;

NS_ASSUME_NONNULL_BEGIN

// The inspector's Said Word row: Auto and a pill for each word of the clip's
// text, bound to the hidden Said Word parameter (TextParameters.h), with its
// own keyframe button as the host shows none for a hidden parameter.
//
// On each refresh tick the pill of the word said at the playhead lights, or
// Auto while the words are paced evenly, and the button fills on a keyframe
// the row knows of: keyframes are read only while the row edits them, off the
// main thread, never on the tick, as Final Cut Pro can hang reading them.
// Picking a word sets it at the playhead, for the whole clip until Said Word
// is keyframed and at a keyframe there once it is, as a host control does;
// Auto takes the keyframes away and paces the words again. The button adds a
// keyframe at the playhead or removes the one there. Each is one undo step.
// The row dims while the clip's look ignores which word is said.
@interface TextSaidWordRow : ICPillStripRow <KFInspectorRefreshable>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock;
// Whether an edit is still on its way to the host: edits run off the main
// thread, as a keyframe call made from it can hang Final Cut Pro.
@property(nonatomic, readonly, getter=isEditing) BOOL editing;
@end

NS_ASSUME_NONNULL_END
