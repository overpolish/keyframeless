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
typedef struct {
  CFAbsoluteTime claimed, counted;
  NSUInteger count;
} TextStyleSlotSeen;

static NSMutableDictionary<NSString *, NSData *> *TextStyleSlotsSeen(void) {
  static NSMutableDictionary *seen;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    seen = [NSMutableDictionary dictionary];
  });
  return seen;
}

static void TextStyleSlotNote(id<PROAPIAccessing> apiManager, UInt32 slot, void (^change)(TextStyleSlotSeen *seen)) {
  NSMutableDictionary *all = TextStyleSlotsSeen();
  NSString *key = [NSString stringWithFormat:@"%p:%u", (__bridge void *)apiManager, (unsigned)slot];
  @synchronized(all) {
    TextStyleSlotSeen seen = {0, 0, 1};
    [all[key] getBytes:&seen length:sizeof(seen)];
    change(&seen);
    all[key] = [NSData dataWithBytes:&seen length:sizeof(seen)];
  }
}

BOOL TextStyleSlotLostKeyframes(id<PROAPIAccessing> apiManager, UInt32 slot) {
  __block BOOL lost = NO;
  TextStyleSlotNote(apiManager, slot, ^(TextStyleSlotSeen *seen) {
    lost = seen->count == 0 && seen->counted > seen->claimed;
  });
  return lost;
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
    NSUInteger count = 0;
    if ([keyframes keyframeCount:&count forParameter:slot andChannel:0]) continue;
    TextStyleSlotNote(apiManager, slot, ^(TextStyleSlotSeen *seen) {
      seen->count = count;
      seen->counted = CFAbsoluteTimeGetCurrent();
    });
    if (!count) continue;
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

NSSet<NSString *> *TextStyleSlotsAnimated(id<PROAPIAccessing> apiManager, CMTime time) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSMutableSet<NSString *> *animated = [NSMutableSet set];
  for (NSNumber *slot in TextStyleSlotsClaimed(apiManager)) {
    NSString *control = TextStyleSlotRead(get, slot.unsignedIntValue, time).control;
    if (control.length) [animated addObject:control];
  }
  return animated;
}

UInt32 TextStyleSlotHolding(id<PROAPIAccessing> apiManager, CMTime time, NSString *key) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  for (NSNumber *slot in TextStyleSlotsClaimed(apiManager))
    if ([TextStyleSlotRead(get, slot.unsignedIntValue, time).control isEqualToString:key]) return slot.unsignedIntValue;
  return 0;
}

static void TextStyleSlotShow(id<PROAPIAccessing> apiManager, UInt32 slot, BOOL shown) {
  id<FxParameterRetrievalAPI_v6> get = [apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  id<FxParameterSettingAPI_v5> set = [apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  FxParameterFlags flags = 0;
  [get getParameterFlags:&flags fromParameter:slot];
  FxParameterFlags wanted = shown ? flags & ~kFxParameterFlag_HIDDEN : flags | kFxParameterFlag_HIDDEN;
  if (wanted != flags) [set setParameterFlags:wanted toParameter:slot];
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
  if (!slot || !TextStyleSlotsList(apiManager, [claimed arrayByAddingObject:@(slot)])) return 0;
  TextStyleSlotNote(apiManager, slot, ^(TextStyleSlotSeen *seen) {
    seen->claimed = CFAbsoluteTimeGetCurrent();
  });
  id<FxDynamicParameterAPI_v3> dynamic = [apiManager apiForProtocol:@protocol(FxDynamicParameterAPI_v3)];
  id<FxKeyframeAPI_v3> keyframes = [apiManager apiForProtocol:@protocol(FxKeyframeAPI_v3)];
  [dynamic setParameter:slot name:name];
  TextStyleSlotShow(apiManager, slot, YES);
  // A slot without keyframes takes a value as its constant, which the first
  // keyframe, added at the time, then holds.
  if (![set setCustomParameterValue:keyed toParameter:slot atTime:time]) return 0;
  FxKeyframe keyframe;
  FxInitKeyframe(keyframe, kFxKeyframe_CurrentVersion);
  keyframe.time = time;
  return [keyframes addKeyframe:&keyframe toParameter:slot andChannel:0] ? 0 : slot;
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
