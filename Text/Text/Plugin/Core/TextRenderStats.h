/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// How long the plugin's per-frame work takes, for the stress test
// (scripts/stress/text-stress.py). While the service's `RenderStats` default
// is on (`defaults write com.keyframeless.Text.PlugIn RenderStats -bool YES`),
// every two seconds it logs how many plugin states and renders ran and their
// mean and longest times, to `com.keyframeless.Text` category `stats`. Off,
// each call costs a check of a flag read again every few seconds.
typedef NS_ENUM(NSInteger, TextStat) {
  TextStatState,
  TextStatRender,
};

// A start time for TextRenderStatsRecord.
uint64_t TextRenderStatsStart(void);
// Counts one call of `kind` that began at `start`.
void TextRenderStatsRecord(TextStat kind, uint64_t start);

NS_ASSUME_NONNULL_END
