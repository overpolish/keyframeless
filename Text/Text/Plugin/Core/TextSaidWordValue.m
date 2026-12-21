/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextSaidWordValue.h"

#import "TextParameters.h"
#import "TextStyleSlots.h"

NSSet<Class> *TextCustomParameterClasses(UInt32 parameterID) {
  if (parameterID == TextParameterSaidWord) return [NSSet setWithObject:TextSaidWordValue.class];
  if (parameterID >= TextParameterStyleSlotFirst && parameterID < TextParameterStyleSlotFirst + TextStyleSlotCount)
    return [NSSet setWithObjects:KFPose.class, KFPoseTiming.class, nil];
  BOOL row = parameterID == TextParameterHeader || parameterID == TextParameterFontRow ||
             parameterID == TextParameterTemplateRow || parameterID == TextParameterTextRow ||
             parameterID == TextParameterStyleRow || parameterID == TextParameterAnimateRow;
  return row ? [NSSet setWithObject:NSNumber.class] : [NSSet set];
}

static NSString *const TextSaidWordKey = @"word";

@implementation TextSaidWordValue

+ (instancetype)valueWithWord:(int)word {
  TextSaidWordValue *value = [[self alloc] init];
  value->_word = word;
  return value;
}

+ (BOOL)supportsSecureCoding {
  return YES;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
  if ((self = [super init])) _word = [coder decodeIntForKey:TextSaidWordKey];
  return self;
}

- (void)encodeWithCoder:(NSCoder *)coder {
  [coder encodeInt:_word forKey:TextSaidWordKey];
}

- (id)copyWithZone:(NSZone *)__unused zone {
  return self;
}

- (BOOL)isEqual:(id)other {
  return [other isKindOfClass:TextSaidWordValue.class] && ((TextSaidWordValue *)other).word == _word;
}

- (NSUInteger)hash {
  return (NSUInteger)_word;
}

// The earlier keyframe's word holds until the next keyframe is reached.
- (NSObject<NSSecureCoding, NSCopying> *)interpolateBetween:(NSObject<NSSecureCoding, NSCopying> *)rightValue
                                                 withWeight:(float)weight {
  return weight >= 1 && [rightValue isKindOfClass:TextSaidWordValue.class] ? rightValue : self;
}

@end
