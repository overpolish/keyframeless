/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextOSC.h"

NS_ASSUME_NONNULL_BEGIN

enum { TextOSCPartNone = 0, TextOSCPartBox = 1 };

// Shared between drawing and pointer handling. Control callbacks arrive on
// several threads, so the state is atomic.
@interface TextOSC ()
@property(nonatomic, weak, readonly) id<PROAPIAccessing> apiManager;
// The pointer rests over the box, so it wears the hover band. A press ends
// the hover: the band goes before anything moves.
@property(atomic) BOOL hovered;
@property(atomic) BOOL dragging;
@property(atomic) CGPoint pressPoint, pressPosition;

- (nullable id<FxOnScreenControlAPI_v4>)oscAPI;
- (CGSize)frameSize;
- (BOOL)readText:(NSString *_Nullable *_Nonnull)text position:(CGPoint *)position atTime:(CMTime)time;
- (CGPoint)frameFromCanvas:(CGPoint)canvas frame:(CGSize)frame;
- (CGRect)boxAtTime:(CMTime)time frame:(CGSize *)frame;
@end

NS_ASSUME_NONNULL_END
