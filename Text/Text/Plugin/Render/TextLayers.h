/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import RenderSupport;

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

// The part of `limit`, in the host's pixels, that `scene` can mark: CGRectNull
// when none. `frame`, `image` and `limit` as in TextRaster.h.
CGRect TextMarkedRegion(TextScene *_Nullable scene, CGSize frame, CGRect image, CGRect limit);

// The masks one region of the output is drawn from, one for each of the
// look's layers in its order, back to front, each in its colour: the face in
// the clip's Color, the rest in their own. Blurred masks are painted with a
// margin of their blur, so regions drawn one by one match one drawn whole.
// Each layer's origin is its offset from the region's bottom-left pixel.
@interface TextLayers : NSObject
+ (instancetype)layersForScene:(nullable TextScene *)scene frame:(CGSize)frame image:(CGRect)image region:(CGRect)region;
@property(nonatomic, readonly) NSUInteger count;
@property(nonatomic, readonly) const RSMaskLayer *layers;
@end

NS_ASSUME_NONNULL_END
