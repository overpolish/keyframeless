/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import PluginHost;

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The inspector's Text row: the clip's text in InspectorControls' text area,
// its accented words drawn in the accent's colour and weight, bound to the
// Text parameter's markup (TextMarkup.h). Typing writes the text with the
// accents following the edit, each change an undo step; a right-click
// accents the word under it, or the selection, when the template has an
// accent, and can clear every accent. A host refresh shows the stored text
// unless the field is being typed in.
@interface TextTextRow : NSView <KFInspectorRefreshable>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock;
@end

NS_ASSUME_NONNULL_END
