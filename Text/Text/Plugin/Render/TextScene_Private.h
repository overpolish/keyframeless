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
  // When each word is said, in seconds into the clip.
  NSMutableData *_saids;
  // Each character, its transform, its word's included, and the opacity it
  // is drawn into the inputs with, while characters move; nil otherwise.
  NSArray<TextCharacter *> *_characters;
  NSMutableData *_characterTransforms, *_characterAlphas;
  // How much faster than its own length each word plays as it is said, to
  // finish by the time the next is said, with a character step to spare when
  // its characters are spread; 1 where it fits.
  NSMutableData *_paces;
}
@end

@interface TextScene (Characters)
// Poses `_characters`, set while the motion moves them (TextScene.h), and
// returns where the characters that show land.
- (CGRect)poseCharactersRevealing:(BOOL)reveal;
@end

// A pose as a transform of frame space about `centre`, with offsets in ems of
// `em`; and a rect's middle.
CGAffineTransform TextPoseTransform(TextPose pose, CGPoint centre, CGFloat em);
CGPoint TextCentre(CGRect rect);

NS_ASSUME_NONNULL_END
