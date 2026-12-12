/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import PluginHost;

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// The inspector's Template row: the gallery of templates, bundled then saved,
// in a grid that scrolls down, a search that narrows it to the templates
// whose name or summary match, and the button that opens the Creator. Picking a tile restyles the clip in
// one undo step; the clip's own template is ringed, read from the Template
// parameter on every refresh tick so Undo shows.
@interface TextTemplateRow : NSView <KFInspectorRefreshable>
- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock;
@property(nonatomic, copy, nullable) void (^onOpenCreator)(void);
@end

NS_ASSUME_NONNULL_END
