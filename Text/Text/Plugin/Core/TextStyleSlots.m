/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyleSlots.h"

#import "TextExposure.h"
#import "TextLook.h"
#import "TextParameters.h"

static TextStyleSlotValue *TextStyleSlotRead(id<FxParameterRetrievalAPI_v6> get, UInt32 slot, CMTime time) {
  NSObject<NSSecureCoding, NSCopying> *value = nil;
  [get getCustomParameterValue:&value fromParameter:slot atTime:time];
  return [value isKindOfClass:TextStyleSlotValue.class] ? (TextStyleSlotValue *)value : nil;
}

NSArray<NSNumber *> *TextStyleSlotsClaimed(id<PROAPIAccessing> apiManager) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSString *list = nil;
  if (![get getStringParameterValue:&list fromParameter:TextParameterStyleSlots]) return @[];
  NSMutableArray<NSNumber *> *slots = [NSMutableArray array];
  for (NSString *word in [list componentsSeparatedByString:@" "]) {
    NSInteger slot = word.integerValue;
    if (slot >= TextParameterStyleSlotFirst && slot < TextParameterStyleSlotFirst + (NSInteger)TextStyleSlotCount &&
        ![slots containsObject:@(slot)])
      [slots addObject:@(slot)];
  }
  return slots;
}

static BOOL TextStyleSlotsList(id<PROAPIAccessing> apiManager, NSArray<NSNumber *> *slots) {
  id<FxParameterSettingAPI_v5> set = [apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  return [set setStringParameterValue:[slots componentsJoinedByString:@" "] toParameter:TextParameterStyleSlots];
}

// What the renderer last found of each claimed slot of an effect, and when it
// was claimed, for the inspector, which cannot list keyframes itself.
@interface TextStyleSlotSeen : NSObject
@property(nonatomic) CFAbsoluteTime claimed, counted;
// The keyframes' times in seconds, in order, as the renderer last listed them;
// nil before it has.
@property(nonatomic, copy, nullable) NSArray<NSNumber *> *times;
@end

@implementation TextStyleSlotSeen
@end

static NSMutableDictionary<NSString *, TextStyleSlotSeen *> *TextStyleSlotsSeen(void) {
  static NSMutableDictionary *seen;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    seen = [NSMutableDictionary dictionary];
  });
  return seen;
}

static void TextStyleSlotNote(id<PROAPIAccessing> apiManager, UInt32 slot, void (^change)(TextStyleSlotSeen *seen)) {
  NSMutableDictionary<NSString *, TextStyleSlotSeen *> *all = TextStyleSlotsSeen();
  NSString *key = [NSString stringWithFormat:@"%p:%u", (__bridge void *)apiManager, (unsigned)slot];
  @synchronized(all) {
    if (!all[key]) all[key] = [[TextStyleSlotSeen alloc] init];
    change(all[key]);
  }
}

// The host adds a keyframe a little after it is asked to, so a count taken
// just after a claim can still find none.
static const CFAbsoluteTime TextStyleSlotSettling = 1;

BOOL TextStyleSlotLostKeyframes(id<PROAPIAccessing> apiManager, UInt32 slot) {
  __block BOOL lost = NO;
  TextStyleSlotNote(apiManager, slot, ^(TextStyleSlotSeen *seen) {
    lost = seen.times && !seen.times.count && seen.counted > seen.claimed + TextStyleSlotSettling;
  });
  return lost;
}

static NSArray<NSNumber *> *TextStyleSlotTimes(id<PROAPIAccessing> apiManager, UInt32 slot) {
  __block NSArray<NSNumber *> *times = nil;
  TextStyleSlotNote(apiManager, slot, ^(TextStyleSlotSeen *seen) {
    times = seen.times;
  });
  return times;
}

// Each offered control of `look` with its key.
static void TextStyleControls(TextLook *look, void (^each)(NSString *key, TextLayer *layer, SSParameter *parameter)) {
  for (TextExposedGroup *group in TextExposedGroups(look))
    for (SSParameter *parameter in group.parameters)
      each(TextStyleControlKey(group.layerIndex, parameter.name), look.layers[group.layerIndex], parameter);
}

static void TextStyleSet(TextLook *look, NSDictionary<NSString *, NSData *> *values) {
  if (!values.count) return;
  TextStyleControls(look, ^(NSString *key, TextLayer *layer, SSParameter *parameter) {
    simd_float4 value;
    if (values[key].length != sizeof(value)) return;
    [values[key] getBytes:&value length:sizeof(value)];
    [layer setValue:value forParameter:parameter];
  });
}

static NSData *TextStyleData(simd_float4 value) {
  return [NSData dataWithBytes:&value length:sizeof(value)];
}

// A slot's value at `now` between keyframes at `times` holding `values`:
// linear between the two around it, the nearest outside them.
static simd_float4 TextStyleSlotSample(const double *times, const simd_float4 *values, NSUInteger count, double now) {
  if (now <= times[0]) return values[0];
  for (NSUInteger i = 1; i < count; ++i)
    if (now < times[i]) {
      double span = times[i] - times[i - 1];
      return span > 0 ? simd_mix(values[i - 1], values[i], (float)((now - times[i - 1]) / span)) : values[i];
    }
  return values[count - 1];
}

void TextStyleSlotsApply(id<PROAPIAccessing> apiManager, CMTime time, TextLook *look) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  id<FxKeyframeAPI_v3> keyframes = [apiManager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  NSArray<NSNumber *> *claimed = TextStyleSlotsClaimed(apiManager);
  if (!get || !claimed.count || !CMTIME_IS_NUMERIC(time)) return;
  // The on-screen control has no keyframe API; it shows held values.
  if (!keyframes) {
    TextStyleSlotsApplyHeld(apiManager, time, look);
    return;
  }
  NSMutableDictionary<NSString *, NSData *> *values = [NSMutableDictionary dictionary];
  for (NSNumber *number in claimed) {
    UInt32 slot = number.unsignedIntValue;
    // When the read began: a keyframe added after it may not be in it.
    CFAbsoluteTime reading = CFAbsoluteTimeGetCurrent();
    NSUInteger count = 0;
    if ([keyframes keyframeCount:&count forParameter:slot andChannel:0]) continue;
    if (!count) {
      TextStyleSlotNote(apiManager, slot, ^(TextStyleSlotSeen *seen) {
        seen.times = @[];
        seen.counted = reading;
      });
      continue;
    }
    double *times = calloc(count, sizeof(double));
    simd_float4 *keyed = calloc(count, sizeof(simd_float4));
    NSString *control = nil;
    NSUInteger found = 0;
    for (NSUInteger i = 0; i < count; ++i) {
      FxKeyframe key;
      FxInitKeyframe(key, kFxKeyframe_CurrentVersion);
      if ([keyframes keyframe:&key forParameter:slot channel:0 andIndex:i]) continue;
      TextStyleSlotValue *value = TextStyleSlotRead(get, slot, key.time);
      if (!value.control.length || (control && ![value.control isEqualToString:control])) continue;
      control = value.control;
      times[found] = CMTimeGetSeconds(key.time);
      keyed[found++] = value.value;
    }
    NSMutableArray<NSNumber *> *listed = [NSMutableArray arrayWithCapacity:found];
    for (NSUInteger i = 0; i < found; ++i) [listed addObject:@(times[i])];
    TextStyleSlotNote(apiManager, slot, ^(TextStyleSlotSeen *seen) {
      seen.times = listed;
      seen.counted = reading;
    });
    if (found) values[control] = TextStyleData(TextStyleSlotSample(times, keyed, found, CMTimeGetSeconds(time)));
    free(times);
    free(keyed);
  }
  TextStyleSet(look, values);
}

void TextStyleSlotsApplyHeld(id<PROAPIAccessing> apiManager, CMTime time, TextLook *look) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSMutableDictionary<NSString *, NSData *> *values = [NSMutableDictionary dictionary];
  for (NSNumber *slot in TextStyleSlotsClaimed(apiManager)) {
    TextStyleSlotValue *value = TextStyleSlotRead(get, slot.unsignedIntValue, time);
    if (value.control.length) values[value.control] = TextStyleData(value.value);
  }
  TextStyleSet(look, values);
}

UInt32 TextStyleSlotHolding(id<PROAPIAccessing> apiManager, CMTime time, NSString *key) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  for (NSNumber *slot in TextStyleSlotsClaimed(apiManager))
    if ([TextStyleSlotRead(get, slot.unsignedIntValue, time).control isEqualToString:key]) return slot.unsignedIntValue;
  return 0;
}

// A slot's flags are its registration's, hidden or not. They are set, not
// read and changed: inside a host action that writes, the host reads a
// slot's flags as none, so a change worked out from them did nothing.
static void TextStyleSlotShow(id<PROAPIAccessing> apiManager, UInt32 slot, BOOL shown) {
  id<FxParameterSettingAPI_v5> set = [apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  FxParameterFlags flags = kFxParameterFlag_CUSTOM_UI | kFxParameterFlag_USE_FULL_VIEW_WIDTH | (shown ? 0 : kFxParameterFlag_HIDDEN);
  [set setParameterFlags:flags toParameter:slot];
}

UInt32 TextStyleSlotKeyframe(id<PROAPIAccessing> apiManager, CMTime time, NSString *key, NSString *name, simd_float4 value) {
  id<FxParameterSettingAPI_v5> set = [apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  TextStyleSlotValue *keyed = [TextStyleSlotValue valueWithControl:key value:value];
  // A slot with keyframes takes a value at a time as a keyframe there.
  UInt32 slot = TextStyleSlotHolding(apiManager, time, key);
  if (slot) return [set setCustomParameterValue:keyed toParameter:slot atTime:time] ? slot : 0;
  NSArray<NSNumber *> *claimed = TextStyleSlotsClaimed(apiManager);
  for (UInt32 candidate = TextParameterStyleSlotFirst; !slot && candidate < TextParameterStyleSlotFirst + TextStyleSlotCount; ++candidate)
    if (![claimed containsObject:@(candidate)]) slot = candidate;
  if (!slot) return 0;
  id<FxDynamicParameterAPI_v3> dynamic = [apiManager apiForProtocol:@protocol(FxDynamicParameterAPI_v3)];
  id<FxKeyframeAPI_v3> keyframes = [apiManager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  // Named and shown before anything is written, the order in which showing a
  // slot was seen to work; written after the slot list, it stayed hidden.
  [dynamic setParameter:slot name:name];
  TextStyleSlotShow(apiManager, slot, YES);
  // A slot without keyframes takes a value as its constant, which the first
  // keyframe, added at the time, then holds.
  if (![set setCustomParameterValue:keyed toParameter:slot atTime:time]) return 0;
  FxKeyframe keyframe;
  FxInitKeyframe(keyframe, kFxKeyframe_CurrentVersion);
  keyframe.time = time;
  if ([keyframes addKeyframe:&keyframe toParameter:slot andChannel:0] ||
      !TextStyleSlotsList(apiManager, [claimed arrayByAddingObject:@(slot)]))
    return 0;
  // Only a count the renderer starts after this frees the slot again.
  TextStyleSlotNote(apiManager, slot, ^(TextStyleSlotSeen *seen) {
    seen.claimed = CFAbsoluteTimeGetCurrent();
  });
  return slot;
}

NSDictionary<NSString *, NSArray<NSNumber *> *> *TextStyleSlotsKeyframeTimes(id<PROAPIAccessing> apiManager, CMTime time) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *all = [NSMutableDictionary dictionary];
  for (NSNumber *slot in TextStyleSlotsClaimed(apiManager)) {
    NSString *control = TextStyleSlotRead(get, slot.unsignedIntValue, time).control;
    if (control.length) all[control] = TextStyleSlotTimes(apiManager, slot.unsignedIntValue) ?: @[];
  }
  return all;
}

double TextStyleSlotsFrame(id<PROAPIAccessing> apiManager) {
  id<FxTimingAPI_v4> timing = [apiManager apiForProtocol:@protocol(FxTimingAPI_v4)];
  CMTime frame = kCMTimeInvalid;
  [timing frameDuration:&frame];
  double seconds = CMTIME_IS_NUMERIC(frame) ? CMTimeGetSeconds(frame) : 0;
  return seconds > 0 ? seconds : 1.0 / 30;
}

BOOL TextStyleSlotDeleteKeyframe(id<PROAPIAccessing> apiManager, CMTime time, NSString *key) {
  UInt32 slot = TextStyleSlotHolding(apiManager, time, key);
  NSArray<NSNumber *> *times = slot ? TextStyleSlotTimes(apiManager, slot) : nil;
  double half = TextStyleSlotsFrame(apiManager) / 2;
  NSUInteger index = [times indexOfObjectPassingTest:^BOOL(NSNumber *at, NSUInteger __unused i, BOOL *__unused stop) {
    return fabs(at.doubleValue - CMTimeGetSeconds(time)) < half;
  }];
  if (index == NSNotFound) return NO;
  id<FxKeyframeAPI_v3> keyframes = [apiManager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  if ([keyframes removeKeyframeAtIndex:index fromParameter:slot andChannel:0]) return NO;
  NSMutableArray<NSNumber *> *left = [times mutableCopy];
  [left removeObjectAtIndex:index];
  TextStyleSlotNote(apiManager, slot, ^(TextStyleSlotSeen *seen) {
    seen.times = left;
  });
  return YES;
}

void TextStyleSlotRelease(id<PROAPIAccessing> apiManager, CMTime time, UInt32 slot) {
  id<FxParameterSettingAPI_v5> set = [apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  id<FxDynamicParameterAPI_v3> dynamic = [apiManager apiForProtocol:@protocol(FxDynamicParameterAPI_v3)];
  NSMutableArray<NSNumber *> *claimed = [TextStyleSlotsClaimed(apiManager) mutableCopy];
  [claimed removeObject:@(slot)];
  TextStyleSlotsList(apiManager, claimed);
  [set setCustomParameterValue:[TextStyleSlotValue emptyValue] toParameter:slot atTime:time];
  TextStyleSlotShow(apiManager, slot, NO);
  [dynamic setParameter:slot name:@""];
}

void TextStyleSlotsFollowLook(id<PROAPIAccessing> apiManager, CMTime time, TextLook *look) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  id<FxDynamicParameterAPI_v3> dynamic = [apiManager apiForProtocol:@protocol(FxDynamicParameterAPI_v3)];
  NSMutableDictionary<NSString *, NSString *> *offered = [NSMutableDictionary dictionary];
  TextStyleControls(look, ^(NSString *key, TextLayer *layer, SSParameter *parameter) {
    offered[key] = [NSString stringWithFormat:@"%@ %@", layer.title, parameter.label];
  });
  // A name given at run time is the plug-in's to give again as a project opens.
  for (NSNumber *slot in TextStyleSlotsClaimed(apiManager)) {
    NSString *name = offered[TextStyleSlotRead(get, slot.unsignedIntValue, time).control];
    if (name) [dynamic setParameter:slot.unsignedIntValue name:name];
    TextStyleSlotShow(apiManager, slot.unsignedIntValue, name != nil);
  }
}
