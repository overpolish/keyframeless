/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import ShaderSupport;

#import "TextStyleRow.h"

NS_ASSUME_NONNULL_BEGIN

@interface TextStyleRow ()
@property(nonatomic, weak, readonly) id<PROAPIAccessing> apiManager;
@property(nonatomic, weak, readonly) KFInspectorClock *clock;
// Freeing slots whose keyframes were removed, or following edits made in
// Video Animation, is under way.
@property(nonatomic) BOOL releasing, following;
// Runs `body` in a host action of its own just after a refresh, which may not
// write.
- (void)later:(void (^)(id<PROAPIAccessing> manager, CMTime time))body;
@end

// The Style panel's keyframe controls (TextStyleRow+Keyframes.m).
@interface TextStyleRow (Keyframes)
// A control's name as its slot and undo step show it.
- (NSString *)nameOf:(SSParameter *)parameter layer:(NSUInteger)layerIndex;
// The diamond: deletes the keyframe at the playhead, or keys the control there.
- (void)keyframe:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex;
// An arrow: the playhead to the control's nearest keyframe that way.
- (void)step:(BOOL)forward toKeyframeOf:(NSString *)key;
// Frees the claimed slots the renderer found emptied.
- (void)releaseEmptySlots;
// Follows keyframes moved or deleted in Video Animation (KFSlotsReconcile).
- (void)followTimeline;
@end

NS_ASSUME_NONNULL_END
