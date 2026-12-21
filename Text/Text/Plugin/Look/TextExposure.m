/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextExposure.h"

@implementation TextExposedGroup

- (instancetype)initWithIndex:(NSUInteger)layerIndex
                        title:(NSString *)title
                       symbol:(NSString *)symbol
                   parameters:(NSArray<SSParameter *> *)parameters {
  if ((self = [super init])) {
    _layerIndex = layerIndex;
    _title = [title copy];
    _symbol = [symbol copy];
    _parameters = [parameters copy];
  }
  return self;
}

@end

NSArray<TextExposedGroup *> *TextExposedGroups(TextLook *look) {
  NSMutableArray<TextExposedGroup *> *groups = [NSMutableArray array];
  NSArray<TextLayer *> *layers = look.layers;
  for (NSUInteger i = layers.count; i-- > 0;) {
    TextLayer *layer = layers[i];
    if (!layer.exposed.count) continue;
    NSMutableArray<SSParameter *> *parameters = [NSMutableArray array];
    for (SSParameter *parameter in layer.parameters)
      if ([layer.exposed containsObject:parameter.name]) [parameters addObject:parameter];
    if (parameters.count) [groups addObject:[[TextExposedGroup alloc] initWithIndex:i title:layer.title symbol:layer.symbol parameters:parameters]];
  }
  return groups;
}
