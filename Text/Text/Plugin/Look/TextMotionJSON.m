/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLookJSON.h"

// The longest a phase's keyframes run and the most one track holds, so a
// template cannot leave a title moving long after it came on.
static const double TextMotionTimeLimit = 2;
static const NSUInteger TextMotionKeyframeLimit = 8;

static NSString *const TextPropertyNames[] = {@"opacity", @"scale",  @"offsetX", @"offsetY",
                                              @"rotate",  @"rotateX", @"rotateY"};
static const NSInteger TextPropertyCount = sizeof(TextPropertyNames) / sizeof(*TextPropertyNames);
static NSString *const TextEasingNames[] = {@"linear", @"ease-in", @"ease-out", @"ease-in-out", @"back-out"};

static NSInteger TextIndexOfName(id name, NSString *const *names, NSInteger count) {
  for (NSInteger i = 0; i < count; ++i)
    if ([name isEqual:names[i]]) return i;
  return -1;
}

static double TextFinite(id value, double low, double high, double fallback) {
  if (![value isKindOfClass:NSNumber.class] || !isfinite([value doubleValue])) return fallback;
  return MIN(MAX([value doubleValue], low), high);
}

static TextMotionTrack *TextTrackFromJSON(id object) {
  if (![object isKindOfClass:NSDictionary.class]) return nil;
  NSInteger property = TextIndexOfName(object[@"property"], TextPropertyNames, TextPropertyCount);
  NSArray *keyframesJSON = object[@"keyframes"];
  if (property < 0 || ![keyframesJSON isKindOfClass:NSArray.class]) return nil;
  NSMutableArray<TextKeyframe *> *keyframes = [NSMutableArray array];
  for (NSDictionary *keyframe in keyframesJSON) {
    if (![keyframe isKindOfClass:NSDictionary.class] || keyframes.count == TextMotionKeyframeLimit) continue;
    NSInteger easing = TextIndexOfName(keyframe[@"easing"], TextEasingNames, 5);
    [keyframes addObject:[[TextKeyframe alloc] initWithTime:TextFinite(keyframe[@"atMs"], 0, TextMotionTimeLimit * 1000, 0) / 1000
                                                      value:TextFinite(keyframe[@"value"], -100, 100, 0)
                                                     easing:easing < 0 ? TextEasingLinear : (TextEasing)easing
                                                  overshoot:TextFinite(keyframe[@"overshoot"], 0, 5, 1.7)]];
  }
  return keyframes.count ? [[TextMotionTrack alloc] initWithProperty:(TextMotionProperty)property keyframes:keyframes]
                         : nil;
}

static NSArray<TextMotionTrack *> *TextTracksFromJSON(id object) {
  NSMutableArray<TextMotionTrack *> *tracks = [NSMutableArray array];
  if ([object isKindOfClass:NSArray.class])
    for (id track in object) {
      TextMotionTrack *read = TextTrackFromJSON(track);
      if (read) [tracks addObject:read];
    }
  return tracks;
}

static TextMotionPhase *TextPhaseFromJSON(id object) {
  NSDictionary *json = [object isKindOfClass:NSDictionary.class] ? object : @{};
  return [[TextMotionPhase alloc] initWithWhole:TextTracksFromJSON(json[@"whole"])
                                           word:TextTracksFromJSON(json[@"word"])
                                      wordDelay:TextFinite(json[@"wordDelayMs"], 0, 1000, 0) / 1000];
}

static NSArray *TextTracksJSON(NSArray<TextMotionTrack *> *tracks) {
  NSMutableArray *json = [NSMutableArray array];
  for (TextMotionTrack *track in tracks) {
    NSMutableArray *keyframes = [NSMutableArray array];
    for (TextKeyframe *keyframe in track.keyframes) {
      NSMutableDictionary *entry =
          [@{@"atMs" : @(round(keyframe.time * 1000)), @"value" : @(keyframe.value)} mutableCopy];
      if (keyframe.easing != TextEasingLinear) entry[@"easing"] = TextEasingNames[keyframe.easing];
      if (keyframe.easing == TextEasingBackOut) entry[@"overshoot"] = @(keyframe.overshoot);
      [keyframes addObject:entry];
    }
    [json addObject:@{@"property" : TextPropertyNames[track.property], @"keyframes" : keyframes}];
  }
  return json;
}

static NSDictionary *TextPhaseJSON(TextMotionPhase *phase) {
  return @{
    @"whole" : TextTracksJSON(phase.whole),
    @"word" : TextTracksJSON(phase.word),
    @"wordDelayMs" : @(round(phase.wordDelay * 1000))
  };
}

@implementation TextMotion (JSON)

+ (instancetype)motionWithJSONObject:(id)object {
  NSDictionary *json = [object isKindOfClass:NSDictionary.class] ? object : @{};
  return [[self alloc] initWithIn:TextPhaseFromJSON(json[@"in"]) out:TextPhaseFromJSON(json[@"out"])];
}

- (NSDictionary<NSString *, id> *)JSONObject {
  return @{@"in" : TextPhaseJSON(self.in), @"out" : TextPhaseJSON(self.out)};
}

@end
