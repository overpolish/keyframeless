/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyleSlots.h"

#import "TextExposure.h"
#import "TextLook.h"

void TextStyleSlotsRegister(void) {
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    KFRegisterSlotTable([[KFSlotTable alloc] initWithListParameter:TextParameterStyleSlots
                                                         firstSlot:TextParameterStyleSlotFirst
                                                             count:TextStyleSlotCount]);
  });
}

SSParameter *TextStyleSizeParameter(void) {
  static SSParameter *size;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    size = [SSDirectives directivesInSource:@"// #float label=\"Size\" min=8 max=400 default=100\nuniform float uSize;\n"].parameters.firstObject;
  });
  return size;
}

NSArray<TextExposedGroup *> *TextStyleGroups(TextLook *look) {
  TextExposedGroup *text = [[TextExposedGroup alloc] initWithIndex:TextStyleTextGroup
                                                             title:@"Text"
                                                            symbol:@"textformat.size"
                                                        parameters:@[ TextStyleSizeParameter() ]];
  return [@[ text ] arrayByAddingObjectsFromArray:TextExposedGroups(look)];
}

NSString *TextStyleControlKey(NSUInteger layerIndex, NSString *uniform) {
  if (layerIndex == TextStyleTextGroup) return [@"text:" stringByAppendingString:uniform];
  return [NSString stringWithFormat:@"%lu:%@", (unsigned long)layerIndex, uniform];
}

KFSlotControl *TextStyleSlotControl(TextLook *_Nullable look, NSUInteger layerIndex, SSParameter *parameter) {
  NSUInteger count = parameter.kind == SSParameterColor ? 4 : parameter.kind == SSParameterPoint ? 2 : 1;
  BOOL isColor = parameter.kind == SSParameterColor;
  NSMutableArray<NSNumber *> *lower = [NSMutableArray array], *upper = [NSMutableArray array];
  for (NSUInteger c = 0; c < count; ++c) {
    [lower addObject:@(isColor ? 0 : parameter.minimum)];
    [upper addObject:@(isColor ? 1 : parameter.maximum)];
  }
  NSString *title = layerIndex < look.layers.count ? look.layers[layerIndex].title : @"";
  return [[KFSlotControl alloc] initWithKey:TextStyleControlKey(layerIndex, parameter.name)
                                       name:layerIndex == TextStyleTextGroup ? parameter.label
                                                                             : [NSString stringWithFormat:@"%@ %@", title, parameter.label]
                             componentCount:count
                                     switch:parameter.kind == SSParameterBool
                                      lower:lower
                                      upper:upper];
}

NSArray<NSNumber *> *TextStyleSlotValues(KFSlotControl *control, simd_float4 value) {
  NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithCapacity:control.componentCount];
  for (NSUInteger c = 0; c < control.componentCount && c < 4; ++c) [values addObject:@(value[c])];
  return values;
}

void TextStyleSlotsApply(id<PROAPIAccessing> apiManager, CMTime time, TextLook *look) {
  NSDictionary<NSNumber *, NSString *> *claimed = KFSlotsClaimed(apiManager);
  if (!claimed.count || !CMTIME_IS_NUMERIC(time)) return;
  NSMutableDictionary<NSString *, NSNumber *> *slots = [NSMutableDictionary dictionary];
  for (NSNumber *slot in claimed) slots[claimed[slot]] = slot;
  for (TextExposedGroup *group in TextExposedGroups(look))
    for (SSParameter *parameter in group.parameters) {
      UInt32 slot = slots[TextStyleControlKey(group.layerIndex, parameter.name)].unsignedIntValue;
      if (!slot) continue;
      KFSlotControl *control = TextStyleSlotControl(look, group.layerIndex, parameter);
      double sampled[4] = {0};
      if (!KFSlotSample(apiManager, slot, control, time, sampled)) continue;
      TextLayer *layer = look.layers[group.layerIndex];
      simd_float4 value = [layer valueForParameter:parameter];
      for (NSUInteger c = 0; c < control.componentCount; ++c) value[c] = (float)sampled[c];
      [layer setValue:value forParameter:parameter];
    }
}

KFSlotControl *TextStyleSizeControl(void) {
  return TextStyleSlotControl(nil, TextStyleTextGroup, TextStyleSizeParameter());
}

double TextStyleSlotsSize(id<PROAPIAccessing> apiManager, CMTime time, double size) {
  KFSlotControl *control = TextStyleSizeControl();
  UInt32 slot = KFSlotHolding(apiManager, control.key);
  double sampled = size;
  return slot && CMTIME_IS_NUMERIC(time) && KFSlotSample(apiManager, slot, control, time, &sampled) ? sampled : size;
}

void TextStyleSlotsFollowLook(id<PROAPIAccessing> apiManager, TextLook *look) {
  NSMutableDictionary<NSString *, NSString *> *names = [NSMutableDictionary dictionary];
  for (TextExposedGroup *group in TextStyleGroups(look))
    for (SSParameter *parameter in group.parameters) {
      KFSlotControl *control = TextStyleSlotControl(look, group.layerIndex, parameter);
      names[control.key] = control.name;
    }
  KFSlotsFollow(apiManager, names);
}
