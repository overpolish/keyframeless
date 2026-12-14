/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextMotion_Private.h"

@implementation TextCharacterTracks

- (instancetype)initWithCycle:(NSArray<NSArray<TextMotionTrack *> *> *)cycle
                       spread:(double)spread
                        order:(TextCharacterOrder)order {
  if ((self = [super init])) {
    _cycle = [cycle copy];
    _spread = MAX(spread, 0);
    _order = order;
  }
  return self;
}

+ (instancetype)none {
  return [[self alloc] initWithCycle:@[] spread:0 order:TextCharacterForward];
}

- (BOOL)isEmpty {
  for (NSArray<TextMotionTrack *> *tracks in self.cycle)
    if (tracks.count) return NO;
  return YES;
}

- (double)duration {
  if (self.isEmpty) return 0;
  double longest = 0;
  for (NSArray<TextMotionTrack *> *tracks in self.cycle) longest = MAX(longest, TextTracksDuration(tracks));
  return longest + self.spread;
}

- (NSArray<TextMotionTrack *> *)tracksOfCharacter:(NSUInteger)index {
  NSUInteger count = self.cycle.count;
  return count ? self.cycle[index % count] : @[];
}

// A share from 0 to 1 that looks random for `index` and stays the same.
static double TextCharacterHash(NSUInteger index) {
  uint32_t x = (uint32_t)index * 2654435761u + 0x9e3779b9u;
  x ^= x >> 15;
  x *= 2246822519u;
  x ^= x >> 13;
  return (double)(x & 0xffffff) / (double)0xffffff;
}

- (double)startOfCharacter:(NSUInteger)index count:(NSUInteger)count {
  if (count < 2 || self.spread <= 0) return 0;
  double last = (double)(count - 1), share = 0;
  switch (self.order) {
  case TextCharacterForward:
    share = (double)index / last;
    break;
  case TextCharacterBackward:
    share = (last - (double)index) / last;
    break;
  case TextCharacterFromMiddle:
    share = fabs((double)index - last / 2) / (last / 2);
    break;
  case TextCharacterRandom:
    share = TextCharacterHash(index);
    break;
  }
  return share * self.spread;
}

@end

@implementation TextMotion (Characters)

- (BOOL)hasCharacterMotion {
  return !self.in.character.isEmpty || !self.words.character.isEmpty || !self.hold.character.isEmpty ||
         !self.out.character.isEmpty;
}

static TextPose TextCharacterPose(TextCharacterTracks *tracks, NSUInteger index, NSUInteger count, double since) {
  if (tracks.isEmpty) return TextPoseRest;
  return TextPoseOfTracks([tracks tracksOfCharacter:index], since - [tracks startOfCharacter:index count:count]);
}

- (TextPose)characterPoseOf:(NSUInteger)index
                      count:(NSUInteger)count
                         at:(double)elapsed
                   duration:(double)duration
                       play:(TextMotionPlay)play {
  TextPose pose = play.in ? TextCharacterPose(self.in.character, index, count, elapsed) : TextPoseRest;
  if (play.out && !self.out.character.isEmpty) {
    double start = duration - self.out.character.duration;
    pose = TextPoseCombined(pose, TextCharacterPose(self.out.character, index, count, elapsed - start));
  }
  return pose;
}

- (TextPose)characterByWordPoseOf:(NSUInteger)index count:(NSUInteger)count since:(double)since {
  return TextCharacterPose(self.words.isEmpty ? self.in.character : self.words.character, index, count, since);
}

- (TextPose)holdPoseOfCharacter:(NSUInteger)index count:(NSUInteger)count at:(double)elapsed weight:(CGFloat)weight {
  TextCharacterTracks *tracks = self.hold.character;
  if (tracks.isEmpty) return TextPoseRest;
  return TextPoseOfWaves([tracks tracksOfCharacter:index], elapsed - [tracks startOfCharacter:index count:count], index,
                         weight);
}

@end
