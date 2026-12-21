/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFSlots_Private.h"

@implementation KFSlotTable

- (instancetype)initWithListParameter:(UInt32)listParameter firstSlot:(UInt32)firstSlot count:(NSUInteger)count {
  if (!(self = [super init])) return nil;
  _listParameter = listParameter;
  _firstSlot = firstSlot;
  _count = count;
  return self;
}

- (BOOL)containsSlot:(NSUInteger)slot {
  return slot >= _firstSlot && slot < _firstSlot + _count;
}

@end

static KFSlotTable *KFRegisteredTable;

void KFRegisterSlotTable(KFSlotTable *table) {
  KFRegisteredTable = table;
}

KFSlotTable *KFSlotTableRegistered(void) {
  return KFRegisteredTable;
}

@implementation KFSlotControl

- (instancetype)initWithKey:(NSString *)key
                       name:(NSString *)name
             componentCount:(NSUInteger)componentCount
                     switch:(BOOL)isSwitch
                      lower:(NSArray<NSNumber *> *)lower
                      upper:(NSArray<NSNumber *> *)upper {
  if (!(self = [super init])) return nil;
  _key = [key copy];
  _name = [name copy];
  _componentCount = componentCount;
  _switchControl = isSwitch;
  _lower = [lower copy];
  _upper = [upper copy];
  return self;
}

@end

NSDictionary<NSNumber *, NSString *> *KFSlotsClaimed(id<PROAPIAccessing> manager) {
  KFSlotTable *table = KFRegisteredTable;
  id<FxParameterRetrievalAPI_v6> get = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSString *list = nil;
  if (!table || ![get getStringParameterValue:&list fromParameter:table.listParameter]) return @{};
  NSMutableDictionary<NSNumber *, NSString *> *claimed = [NSMutableDictionary dictionary];
  for (NSString *entry in [list componentsSeparatedByString:@" "]) {
    NSRange equals = [entry rangeOfString:@"="];
    if (equals.location == NSNotFound || equals.location + 1 >= entry.length) continue;
    NSInteger slot = [entry substringToIndex:equals.location].integerValue;
    if (slot > 0 && [table containsSlot:(NSUInteger)slot]) claimed[@(slot)] = [entry substringFromIndex:equals.location + 1];
  }
  return claimed;
}

BOOL KFSlotsList(id<PROAPIAccessing> manager, NSDictionary<NSNumber *, NSString *> *claimed) {
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  NSMutableArray<NSString *> *entries = [NSMutableArray array];
  for (NSNumber *slot in [claimed.allKeys sortedArrayUsingSelector:@selector(compare:)])
    [entries addObject:[NSString stringWithFormat:@"%@=%@", slot, claimed[slot]]];
  return [set setStringParameterValue:[entries componentsJoinedByString:@" "] toParameter:KFRegisteredTable.listParameter];
}

UInt32 KFSlotHolding(id<PROAPIAccessing> manager, NSString *key) {
  NSDictionary<NSNumber *, NSString *> *claimed = KFSlotsClaimed(manager);
  for (NSNumber *slot in claimed)
    if ([claimed[slot] isEqualToString:key]) return slot.unsignedIntValue;
  return 0;
}

KFPose *KFSlotRead(id<PROAPIAccessing> manager, UInt32 slot, CMTime time) {
  id<FxParameterRetrievalAPI_v6> get = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSObject<NSSecureCoding, NSCopying> *value = nil;
  if (![get getCustomParameterValue:&value fromParameter:slot atTime:time]) return nil;
  return [value isKindOfClass:KFPose.class] ? (KFPose *)value : nil;
}

// A slot's flags are its registration's, hidden or not. They are set, not
// read and changed: inside a host action that writes, the host reads a
// slot's flags as none, so a change worked out from them did nothing.
void KFSlotShow(id<PROAPIAccessing> manager, UInt32 slot, BOOL shown) {
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  FxParameterFlags flags = kFxParameterFlag_CUSTOM_UI | kFxParameterFlag_USE_FULL_VIEW_WIDTH | (shown ? 0 : kFxParameterFlag_HIDDEN);
  [set setParameterFlags:flags toParameter:slot];
}

double KFSlotsFrame(id<PROAPIAccessing> manager) {
  id<FxTimingAPI_v4> timing = [manager apiForProtocol:@protocol(FxTimingAPI_v4)];
  CMTime frame = kCMTimeInvalid;
  [timing frameDuration:&frame];
  double seconds = CMTIME_IS_NUMERIC(frame) ? CMTimeGetSeconds(frame) : 0;
  return seconds > 0 ? seconds : 1.0 / 30;
}

BOOL KFSlotSameTime(id<PROAPIAccessing> manager, double a, double b) {
  return fabs(a - b) < KFSlotsFrame(manager) / 2;
}

void KFSlotRelease(id<PROAPIAccessing> manager, CMTime time, UInt32 slot) {
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  id<FxDynamicParameterAPI_v3> dynamic = [manager apiForProtocol:@protocol(FxDynamicParameterAPI_v3)];
  NSMutableDictionary<NSNumber *, NSString *> *claimed = [KFSlotsClaimed(manager) mutableCopy];
  [claimed removeObjectForKey:@(slot)];
  KFSlotsList(manager, claimed);
  [set setCustomParameterValue:[KFPose emptyPose] toParameter:slot atTime:time];
  KFSlotShow(manager, slot, NO);
  [dynamic setParameter:slot name:@""];
}

void KFSlotsFollow(id<PROAPIAccessing> manager, NSDictionary<NSString *, NSString *> *names) {
  id<FxDynamicParameterAPI_v3> dynamic = [manager apiForProtocol:@protocol(FxDynamicParameterAPI_v3)];
  NSDictionary<NSNumber *, NSString *> *claimed = KFSlotsClaimed(manager);
  for (NSNumber *slot in claimed) {
    NSString *name = names[claimed[slot]];
    if (name) [dynamic setParameter:slot.unsignedIntValue name:name];
    KFSlotShow(manager, slot.unsignedIntValue, name != nil);
  }
}
