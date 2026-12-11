/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#pragma once
#import <AppKit/AppKit.h>
#import <FxPlug/FxPlugSDK.h>

NS_ASSUME_NONNULL_BEGIN

/// Inspector views poll: the host has no callback for parameter changes made
/// elsewhere, such as Undo, or for playhead movement.
@protocol KFInspectorRefreshable <NSObject>
/// Read host state and update the view. The caller owns the action scope, so
/// implementations must not open or close one, and must not write parameters.
- (void)refreshInspectorValuesInAction:(id<FxCustomParameterActionAPI_v4>)action;
@optional
/// The view a refresh draws into. The host runs no draw cycle of its own while
/// nothing moves, so marking a view dirty leaves it showing the state before
/// the edit until the pointer moves. The clock displays this view after every
/// refresh, which costs nothing when nothing is dirty.
- (NSView *)inspectorRefreshView;
@end

/// One refresh clock per plugin instance. Every registered view is refreshed
/// from a single host action per tick, rather than each view opening its own.
///
/// Registrations are weak and the timer only runs while views are registered.
/// It runs in the default run loop mode, because opening a host action inside
/// an AppKit tracking loop is what the menu paths deliberately avoid.
@interface KFInspectorClock : NSObject
- (instancetype)initWithManager:(id<PROAPIAccessing>)manager;
- (void)addView:(id<KFInspectorRefreshable>)view;
- (void)removeView:(id<KFInspectorRefreshable>)view;
/// Refresh every registered view now, in one action, so a freshly shown row
/// does not wait for the next tick.
- (void)refreshNow;
@end

NS_ASSUME_NONNULL_END
