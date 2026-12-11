/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextOSC.h"

NS_ASSUME_NONNULL_BEGIN

// State shared between the control's callbacks, which arrive on several
// threads, so it is atomic.
@interface TextOSC ()
@property(nonatomic, weak, readonly) id<PROAPIAccessing> apiManager;
// The pointer rests over the box, so it wears the hover band, which a drag
// keeps. `hoverStarted` is the system uptime the band began growing at.
@property(atomic) BOOL hovered;
@property(atomic) NSTimeInterval hoverStarted;
@property(atomic) BOOL dragging;
@property(atomic) CGPoint pressPoint, pressPosition;
@end

// The host's geometry and the parameters the box is built from, in
// TextOSC+Geometry.m. Frame space is described in TextLayout.h.
@interface TextOSC (Geometry)
- (nullable id<FxOnScreenControlAPI_v4>)oscAPI;
- (CGSize)frameSize;
- (BOOL)readText:(NSString *_Nullable *_Nonnull)text position:(CGPoint *)position atTime:(CMTime)time;
- (CGPoint)canvasFromFrame:(CGPoint)point frame:(CGSize)frame;
- (CGPoint)frameFromCanvas:(CGPoint)canvas frame:(CGSize)frame;
// The box the control draws and hit-tests, in frame space at `time`: the
// text's box padded by a fixed margin on screen, so it looks the same at any
// zoom. CGRectNull when there is no text.
- (CGRect)boxAtTime:(CMTime)time frame:(CGSize *)frame;
@end

NS_ASSUME_NONNULL_END
