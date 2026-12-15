/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextScene_Private.h"

@implementation TextScene (Characters)

// Each character's pose about its own middle, then its word's: in and out
// across the whole text, or as its word is said, and the hold's waves. Returns
// where the characters that show land.
- (CGRect)poseCharactersRevealing:(BOOL)reveal {
  TextTiming timing = self.state.timing;
  TextMotion *motion = self.state.look.motion;
  NSArray<TextCharacter *> *characters = self.layout.characters;
  NSUInteger count = characters.count;
  _characters = characters;
  _characterTransforms = [NSMutableData dataWithLength:MAX(count, (NSUInteger)1) * sizeof(CGAffineTransform)];
  _characterAlphas = [NSMutableData dataWithLength:MAX(count, (NSUInteger)1) * sizeof(CGFloat)];
  CGAffineTransform *transforms = _characterTransforms.mutableBytes;
  CGFloat *alphas = _characterAlphas.mutableBytes;
  const CGAffineTransform *wordTransforms = _transforms.bytes;
  const CGFloat *wordAlphas = _inputAlphas.bytes;
  // Within its word: where each character stands and how many share it.
  NSMutableData *perWord = [NSMutableData dataWithLength:MAX(_words.count, (NSUInteger)1) * sizeof(NSUInteger)];
  NSUInteger *wordCounts = perWord.mutableBytes;
  for (TextCharacter *character in characters) ++wordCounts[character.word];
  NSMutableData *seen = [NSMutableData dataWithLength:perWord.length];
  NSUInteger *before = seen.mutableBytes;
  CGRect glyphs = CGRectNull;
  for (NSUInteger i = 0; i < count; ++i) {
    TextCharacter *character = characters[i];
    NSUInteger word = character.word;
    TextPose pose;
    if (reveal) {
      pose = [motion characterByWordPoseOf:before[word] count:wordCounts[word] since:[self sinceSaidOfWord:word]];
      TextMotionPlay outOnly = {NO, timing.play.out};
      pose = TextPoseCombined(pose, [motion characterPoseOf:i count:count at:timing.elapsed duration:timing.duration play:outOnly]);
    } else {
      pose = [motion characterPoseOf:i count:count at:timing.elapsed duration:timing.duration play:timing.play];
    }
    pose = TextPoseCombined(pose, [motion holdPoseOfCharacter:i count:count at:timing.elapsed weight:self.holdWeight]);
    ++before[word];
    transforms[i] = CGAffineTransformConcat(TextPoseTransform(pose, TextCentre(character.bounds), self.em), wordTransforms[word]);
    alphas[i] = pose.opacity * wordAlphas[word];
    if (alphas[i] > 0) glyphs = CGRectUnion(glyphs, CGRectApplyAffineTransform(character.bounds, transforms[i]));
  }
  return glyphs;
}

@end
