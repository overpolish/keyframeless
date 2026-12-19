/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyleSlotValue.h"

static NSString *const TextStyleSlotControlKey = @"control", *const TextStyleSlotValueKey = @"value";

NSString *TextStyleControlKey(NSUInteger layerIndex, NSString *uniform) {
  return [NSString stringWithFormat:@"%lu:%@", (unsigned long)layerIndex, uniform];
}

@implementation TextStyleSlotValue

+ (instancetype)emptyValue {
  return [self valueWithControl:@"" value:0];
}

+ (instancetype)valueWithControl:(NSString *)control value:(simd_float4)value {
  TextStyleSlotValue *slot = [[self alloc] init];
  slot->_control = [control copy];
  slot->_value = value;
  return slot;
}

+ (BOOL)supportsSecureCoding {
  return YES;
}

- (void)encodeWithCoder:(NSCoder *)coder {
  [coder encodeObject:_control forKey:TextStyleSlotControlKey];
  [coder encodeObject:@[ @(_value.x), @(_value.y), @(_value.z), @(_value.w) ] forKey:TextStyleSlotValueKey];
}

- (instancetype)initWithCoder:(NSCoder *)coder {
  if (!(self = [super init])) return nil;
  NSString *control = [coder decodeObjectOfClass:NSString.class forKey:TextStyleSlotControlKey];
  NSArray *value = [coder decodeObjectOfClasses:[NSSet setWithObjects:NSArray.class, NSNumber.class, nil] forKey:TextStyleSlotValueKey];
  _control = [control isKindOfClass:NSString.class] ? [control copy] : @"";
  if ([value isKindOfClass:NSArray.class] && value.count == 4)
    _value = (simd_float4){[value[0] floatValue], [value[1] floatValue], [value[2] floatValue], [value[3] floatValue]};
  return self;
}

- (id)copyWithZone:(NSZone *)__unused zone {
  return self;
}

- (BOOL)isEqual:(id)other {
  return [other isKindOfClass:TextStyleSlotValue.class] && [((TextStyleSlotValue *)other).control isEqualToString:_control] &&
         simd_equal(((TextStyleSlotValue *)other).value, _value);
}

- (NSUInteger)hash {
  return _control.hash;
}

// The renderer interpolates from the keyframes' own times and values, so the
// host holds the earlier keyframe's value between them.
- (NSObject<NSSecureCoding, NSCopying> *)interpolateBetween:(NSObject<NSSecureCoding, NSCopying> *)rightValue
                                                 withWeight:(float)weight {
  return weight >= 1 && [rightValue isKindOfClass:TextStyleSlotValue.class] ? rightValue : self;
}

@end
