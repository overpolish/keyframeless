/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextRenderStats.h"

#import <mach/mach_time.h>
#import <os/lock.h>
#import <os/log.h>

static const double TextStatsInterval = 2, TextStatsRecheck = 5;

typedef struct {
  uint64_t count;
  double total, longest;
} TextStatTally;

static os_unfair_lock TextStatsLock = OS_UNFAIR_LOCK_INIT;
static TextStatTally TextStatsTallies[2];
static double TextStatsEmitted, TextStatsChecked = -1e9;
static BOOL TextStatsOn;

static double TextStatsSeconds(uint64_t ticks) {
  static mach_timebase_info_data_t base;
  if (!base.denom) mach_timebase_info(&base);
  return (double)ticks * base.numer / base.denom / 1e9;
}

uint64_t TextRenderStatsStart(void) {
  return mach_absolute_time();
}

// Runs with the lock held: the default is read again every few seconds, so
// turning it on reaches a running service.
static BOOL TextStatsEnabled(double now) {
  if (now - TextStatsChecked >= TextStatsRecheck) {
    TextStatsChecked = now;
    TextStatsOn = [NSUserDefaults.standardUserDefaults boolForKey:@"RenderStats"];
  }
  return TextStatsOn;
}

void TextRenderStatsRecord(TextStat kind, uint64_t start) {
  uint64_t end = mach_absolute_time();
  double now = TextStatsSeconds(end), took = TextStatsSeconds(end - start) * 1000;
  TextStatTally state = {0}, render = {0};
  os_unfair_lock_lock(&TextStatsLock);
  if (!TextStatsEnabled(now)) {
    os_unfair_lock_unlock(&TextStatsLock);
    return;
  }
  TextStatTally *tally = &TextStatsTallies[kind];
  tally->count++;
  tally->total += took;
  tally->longest = MAX(tally->longest, took);
  BOOL emit = now - TextStatsEmitted >= TextStatsInterval;
  if (emit) {
    state = TextStatsTallies[TextStatState];
    render = TextStatsTallies[TextStatRender];
    memset(TextStatsTallies, 0, sizeof TextStatsTallies);
    TextStatsEmitted = now;
  }
  os_unfair_lock_unlock(&TextStatsLock);
  if (!emit) return;
  static os_log_t log;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ log = os_log_create("com.keyframeless.Text", "stats"); });
  os_log(log, "states %llu mean %.3f ms max %.3f ms; renders %llu mean %.3f ms max %.3f ms", state.count,
         state.count ? state.total / state.count : 0, state.longest, render.count,
         render.count ? render.total / render.count : 0, render.longest);
}
