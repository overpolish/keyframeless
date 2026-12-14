/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextScene.h"

NS_ASSUME_NONNULL_BEGIN

@interface TextScene () {
 @package
  NSArray<TextWord *> *_words;
  // Each word's transform and opacity, indexed like `_words`, and the opacity
  // its glyphs are drawn into the inputs with.
  NSMutableData *_transforms, *_alphas, *_inputAlphas;
  // When each word comes on, in seconds into the clip, while revealsWords.
  NSMutableData *_reveals;
}
@end

NS_ASSUME_NONNULL_END
