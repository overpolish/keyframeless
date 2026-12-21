/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import PoseLanes;
@import ShaderSupport;

#import "TextStyleRow.h"

NS_ASSUME_NONNULL_BEGIN

@interface TextStyleRow ()
@property(nonatomic, weak, readonly) id<PROAPIAccessing> apiManager;
@property(nonatomic, weak, readonly) KFInspectorClock *clock;
// Freeing slots whose keyframes were removed is under way.
@property(nonatomic) BOOL releasing;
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
// Changes the control's keypose at `seconds`, one undo step named `undoName`
// and the control's name.
- (void)changeKeyposeOf:(SSParameter *)parameter
                ofLayer:(NSUInteger)layerIndex
                     at:(double)seconds
                  named:(NSString *)undoName
                 change:(KFPose *_Nullable (^)(KFPose *keypose))change;
// Deletes the control's keypose at `seconds`.
- (void)deleteKeyposeOf:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex at:(double)seconds;
// Moves the control's keypose at `from` to `to`.
- (void)moveKeyposeOf:(SSParameter *)parameter ofLayer:(NSUInteger)layerIndex from:(double)from to:(double)to;
// Puts the host's playhead at `seconds` on the clip's media clock.
- (void)seekTo:(double)seconds;
// An arrow: the playhead to the control's nearest keyframe that way.
- (void)step:(BOOL)forward toKeyframeOf:(NSString *)key;
// Frees the claimed slots the renderer found emptied.
- (void)releaseEmptySlots;
@end

NS_ASSUME_NONNULL_END
