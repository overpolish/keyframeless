/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// A keyframe button for a row whose parameter the host does not show, drawn
// as the host draws its own in the inspector's keyframe gutter: a diamond,
// outlined, and filled while the playhead is on a keyframe.
@interface ICKeyframeButton : NSButton
@property(nonatomic, getter=isKeyed) BOOL keyed;
@end

NS_ASSUME_NONNULL_END
