/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayerMotion.h"

#import "TextMotionJSON.h"

@implementation TextLayerMotion

- (instancetype)initWithIn:(NSArray<TextMotionTrack *> *)in
                     words:(NSArray<TextMotionTrack *> *)words
                      hold:(NSArray<TextMotionTrack *> *)hold
                       out:(NSArray<TextMotionTrack *> *)out {
  if ((self = [super init])) {
    _in = [in copy];
    _words = [words copy];
    _hold = [hold copy];
    _out = [out copy];
  }
  return self;
}

+ (instancetype)none {
  return [[self alloc] initWithIn:@[] words:@[] hold:@[] out:@[]];
}

+ (instancetype)layerMotionWithJSONObject:(id)object {
  NSDictionary *json = [object isKindOfClass:NSDictionary.class] ? object : @{};
  return [[self alloc] initWithIn:TextValueTracksFromJSON(json[@"in"], NO)
                            words:TextValueTracksFromJSON(json[@"words"], NO)
                             hold:TextValueTracksFromJSON(json[@"hold"], YES)
                              out:TextValueTracksFromJSON(json[@"out"], NO)];
}

- (BOOL)isEmpty {
  return !self.in.count && !self.words.count && !self.hold.count && !self.out.count;
}

static double TextLongest(NSArray<TextMotionTrack *> *tracks) {
  double longest = 0;
  for (TextMotionTrack *track in tracks) longest = MAX(longest, track.duration);
  return longest;
}

- (double)inDuration {
  return TextLongest(self.in);
}

- (double)wordsDuration {
  return TextLongest(self.words);
}

- (double)outDuration {
  return TextLongest(self.out);
}

- (CGFloat)factorForValue:(NSString *)name
                       at:(double)elapsed
                 duration:(double)duration
                     play:(TextMotionPlay)play
                   weight:(CGFloat)weight {
  CGFloat factor = play.in ? [self inFactorForValue:name at:elapsed] : 1;
  if (play.out) {
    double start = duration - self.outDuration;
    for (TextMotionTrack *track in self.out)
      if ([track.valueName isEqualToString:name]) factor *= [track valueAtTime:elapsed - start];
  }
  if (weight > 0)
    for (TextMotionTrack *track in self.hold)
      if ([track.valueName isEqualToString:name]) factor *= 1 + weight * TextWaveAt(track.wave, elapsed, 0);
  return factor;
}

static CGFloat TextFactorOfTracks(NSArray<TextMotionTrack *> *tracks, NSString *name, double elapsed) {
  CGFloat factor = 1;
  for (TextMotionTrack *track in tracks)
    if ([track.valueName isEqualToString:name]) factor *= [track valueAtTime:elapsed];
  return factor;
}

- (CGFloat)inFactorForValue:(NSString *)name at:(double)elapsed {
  return TextFactorOfTracks(self.in, name, elapsed);
}

- (CGFloat)wordsFactorForValue:(NSString *)name at:(double)elapsed {
  return TextFactorOfTracks(self.words, name, elapsed);
}

- (NSDictionary<NSString *, id> *)JSONObject {
  if (self.isEmpty) return nil;
  NSMutableDictionary *json = [NSMutableDictionary dictionary];
  if (self.in.count) json[@"in"] = TextTracksJSON(self.in);
  if (self.words.count) json[@"words"] = TextTracksJSON(self.words);
  if (self.hold.count) json[@"hold"] = TextTracksJSON(self.hold);
  if (self.out.count) json[@"out"] = TextTracksJSON(self.out);
  return json;
}

@end
