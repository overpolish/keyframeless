/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

@interface TextScene () {
 @package
  CGAffineTransform _whole;
  CGFloat _alpha;
  NSArray<TextWord *> *_words;
  // Each word's transform and alpha, indexed like `_words`.
  NSMutableData *_transforms, *_alphas;
}
@end

// Marks that follow the said word.
@interface TextScene (Said)
// Paints a pill or underline layer's mark into `context`, already in frame
// space under the whole text's transform.
- (void)paintSaidMark:(TextPaintKind)kind layer:(TextLayer *)layer inContext:(CGContextRef)context;
@end

NS_ASSUME_NONNULL_END
