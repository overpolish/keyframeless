/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLookJSON.h"
#import "TextMotionJSON.h"

// The longest a phase's keyframes run and the most one track holds, so a
// template cannot leave a title moving long after it came on.
static const double TextMotionTimeLimit = 2;
static const NSUInteger TextMotionKeyframeLimit = 8;

static NSString *const TextPropertyNames[] = {@"opacity", @"scale",  @"offsetX", @"offsetY",
                                              @"rotate",  @"rotateX", @"rotateY"};
static const NSInteger TextPropertyCount = sizeof(TextPropertyNames) / sizeof(*TextPropertyNames);
static NSString *const TextEasingNames[] = {@"linear", @"ease-in", @"ease-out", @"ease-in-out", @"back-out"};
static NSString *const TextWaveShapeNames[] = {@"none", @"sine", @"triangle", @"noise"};
// Indexed by TextCharacterOrder.
static NSString *const TextCharacterOrderNames[] = {@"forward", @"backward", @"middle", @"random"};
// The most sets a cycle holds and the longest a spread runs, in milliseconds.
static const NSUInteger TextCharacterCycleLimit = 8;
static const double TextCharacterSpreadHigh = 5000;
// A wave's period and stagger in milliseconds, kept to what reads as motion.
static const double TextWavePeriodLow = 100, TextWavePeriodHigh = 30000, TextWaveStaggerHigh = 5000;

static NSInteger TextIndexOfName(id name, NSString *const *names, NSInteger count) {
  for (NSInteger i = 0; i < count; ++i)
    if ([name isEqual:names[i]]) return i;
  return -1;
}

static double TextFinite(id value, double low, double high, double fallback) {
  if (![value isKindOfClass:NSNumber.class] || !isfinite([value doubleValue])) return fallback;
  return MIN(MAX([value doubleValue], low), high);
}

static NSArray<TextKeyframe *> *TextKeyframesFromJSON(id object) {
  NSMutableArray<TextKeyframe *> *keyframes = [NSMutableArray array];
  if (![object isKindOfClass:NSArray.class]) return keyframes;
  for (NSDictionary *keyframe in object) {
    if (![keyframe isKindOfClass:NSDictionary.class] || keyframes.count == TextMotionKeyframeLimit) continue;
    NSInteger easing = TextIndexOfName(keyframe[@"easing"], TextEasingNames, 5);
    [keyframes addObject:[[TextKeyframe alloc] initWithTime:TextFinite(keyframe[@"atMs"], 0, TextMotionTimeLimit * 1000, 0) / 1000
                                                      value:TextFinite(keyframe[@"value"], -100, 100, 0)
                                                     easing:easing < 0 ? TextEasingLinear : (TextEasing)easing
                                                  overshoot:TextFinite(keyframe[@"overshoot"], 0, 5, 1.7)]];
  }
  return keyframes;
}

static BOOL TextWaveFromJSON(id object, TextWave *wave) {
  if (![object isKindOfClass:NSDictionary.class]) return NO;
  NSInteger shape = TextIndexOfName(object[@"shape"], TextWaveShapeNames, 4);
  if (shape <= 0) return NO;
  *wave = (TextWave){(TextWaveShape)shape, (CGFloat)TextFinite(object[@"amplitude"], -100, 100, 0),
                     TextFinite(object[@"periodMs"], TextWavePeriodLow, TextWavePeriodHigh, 1000) / 1000,
                     TextFinite(object[@"staggerMs"], 0, TextWaveStaggerHigh, 0) / 1000};
  return YES;
}

// A pose's track names its property, a layer's its control's uniform; the
// hold phase's carries a wave, the others' keyframes.
static TextMotionTrack *TextTrackFromJSON(id object, BOOL hold, BOOL values) {
  if (![object isKindOfClass:NSDictionary.class]) return nil;
  id name = object[@"value"];
  NSInteger property = TextIndexOfName(object[@"property"], TextPropertyNames, TextPropertyCount);
  if (values ? !([name isKindOfClass:NSString.class] && [name length]) : property < 0) return nil;
  if (hold) {
    TextWave wave;
    if (!TextWaveFromJSON(object[@"wave"], &wave)) return nil;
    return values ? [[TextMotionTrack alloc] initWithValue:name wave:wave]
                  : [[TextMotionTrack alloc] initWithProperty:(TextMotionProperty)property wave:wave];
  }
  NSArray<TextKeyframe *> *keyframes = TextKeyframesFromJSON(object[@"keyframes"]);
  if (!keyframes.count) return nil;
  return values ? [[TextMotionTrack alloc] initWithValue:name keyframes:keyframes]
                : [[TextMotionTrack alloc] initWithProperty:(TextMotionProperty)property keyframes:keyframes];
}

static NSArray<TextMotionTrack *> *TextTracksOfJSON(id object, BOOL hold, BOOL values) {
  NSMutableArray<TextMotionTrack *> *tracks = [NSMutableArray array];
  if ([object isKindOfClass:NSArray.class])
    for (id track in object) {
      TextMotionTrack *read = TextTrackFromJSON(track, hold, values);
      if (read) [tracks addObject:read];
    }
  return tracks;
}

NSArray<TextMotionTrack *> *TextValueTracksFromJSON(id object, BOOL hold) {
  return TextTracksOfJSON(object, hold, YES);
}

static TextCharacterTracks *TextCharacterFromJSON(id object, BOOL hold) {
  if (![object isKindOfClass:NSDictionary.class]) return TextCharacterTracks.none;
  NSMutableArray<NSArray<TextMotionTrack *> *> *cycle = [NSMutableArray array];
  id sets = object[@"cycle"];
  if ([sets isKindOfClass:NSArray.class])
    for (id set in sets)
      if (cycle.count < TextCharacterCycleLimit) [cycle addObject:TextTracksOfJSON(set, hold, NO)];
  NSInteger order = TextIndexOfName(object[@"order"], TextCharacterOrderNames, 4);
  return [[TextCharacterTracks alloc] initWithCycle:cycle
                                             spread:TextFinite(object[@"spreadMs"], 0, TextCharacterSpreadHigh, 0) / 1000
                                              order:order < 0 ? TextCharacterForward : (TextCharacterOrder)order];
}

// Word by Word has no tracks for the whole text, which plays none of it.
static TextMotionPhase *TextPhaseFromJSON(id object, BOOL hold, BOOL whole) {
  NSDictionary *json = [object isKindOfClass:NSDictionary.class] ? object : @{};
  return [[TextMotionPhase alloc] initWithWhole:whole ? TextTracksOfJSON(json[@"whole"], hold, NO) : @[]
                                           word:TextTracksOfJSON(json[@"word"], hold, NO)
                                      character:TextCharacterFromJSON(json[@"character"], hold)];
}

// A value as JSON writes it shortest: a double such as 0.8 would otherwise
// come out with all seventeen digits, 0.80000000000000004.
static NSNumber *TextJSONNumber(double value) {
  return [NSDecimalNumber decimalNumberWithString:[NSString stringWithFormat:@"%.15g", value]
                                           locale:@{NSLocaleDecimalSeparator : @"."}];
}

NSArray *TextTracksJSON(NSArray<TextMotionTrack *> *tracks) {
  NSMutableArray *json = [NSMutableArray array];
  for (TextMotionTrack *track in tracks) {
    NSMutableDictionary *entry = [NSMutableDictionary dictionary];
    if (track.valueName) entry[@"value"] = track.valueName;
    else entry[@"property"] = TextPropertyNames[track.property];
    TextWave wave = track.wave;
    if (wave.shape != TextWaveNone) {
      NSMutableDictionary *waveJSON = [@{@"shape" : TextWaveShapeNames[wave.shape], @"amplitude" : TextJSONNumber(wave.amplitude),
                                         @"periodMs" : @(round(wave.period * 1000))} mutableCopy];
      if (wave.stagger > 0) waveJSON[@"staggerMs"] = @(round(wave.stagger * 1000));
      entry[@"wave"] = waveJSON;
    } else {
      NSMutableArray *keyframes = [NSMutableArray array];
      for (TextKeyframe *keyframe in track.keyframes) {
        NSMutableDictionary *key =
            [@{@"atMs" : @(round(keyframe.time * 1000)), @"value" : TextJSONNumber(keyframe.value)} mutableCopy];
        if (keyframe.easing != TextEasingLinear) key[@"easing"] = TextEasingNames[keyframe.easing];
        if (keyframe.easing == TextEasingBackOut) key[@"overshoot"] = TextJSONNumber(keyframe.overshoot);
        [keyframes addObject:key];
      }
      entry[@"keyframes"] = keyframes;
    }
    [json addObject:entry];
  }
  return json;
}

// Characters show only where they move, as most phases leave them still.
static NSDictionary *TextPhaseJSON(TextMotionPhase *phase, BOOL whole) {
  NSMutableDictionary *json = [@{@"word" : TextTracksJSON(phase.word)} mutableCopy];
  if (whole) json[@"whole"] = TextTracksJSON(phase.whole);
  TextCharacterTracks *character = phase.character;
  if (!character.isEmpty) {
    NSMutableArray *cycle = [NSMutableArray array];
    for (NSArray<TextMotionTrack *> *tracks in character.cycle) [cycle addObject:TextTracksJSON(tracks)];
    json[@"character"] = @{
      @"cycle" : cycle,
      @"spreadMs" : @(round(character.spread * 1000)),
      @"order" : TextCharacterOrderNames[character.order]
    };
  }
  return json;
}

@implementation TextMotion (JSON)

+ (instancetype)motionWithJSONObject:(id)object {
  NSDictionary *json = [object isKindOfClass:NSDictionary.class] ? object : @{};
  return [[self alloc] initWithIn:TextPhaseFromJSON(json[@"in"], NO, YES)
                            words:TextPhaseFromJSON(json[@"words"], NO, NO)
                             hold:TextPhaseFromJSON(json[@"hold"], YES, YES)
                              out:TextPhaseFromJSON(json[@"out"], NO, YES)];
}

// A look without a hold or Word by Word phase leaves it out, as the bundled
// ones mostly do.
- (NSDictionary<NSString *, id> *)JSONObject {
  NSMutableDictionary *json = [@{@"in" : TextPhaseJSON(self.in, YES), @"out" : TextPhaseJSON(self.out, YES)} mutableCopy];
  if (!self.hold.isEmpty) json[@"hold"] = TextPhaseJSON(self.hold, YES);
  if (!self.words.isEmpty) json[@"words"] = TextPhaseJSON(self.words, NO);
  return json;
}

@end
