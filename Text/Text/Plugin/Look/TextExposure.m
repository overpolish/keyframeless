/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextExposure.h"

@implementation TextExposedGroup

- (instancetype)initWithLayerIndex:(NSUInteger)layerIndex title:(NSString *)title parameters:(NSArray<SSParameter *> *)parameters {
  if ((self = [super init])) {
    _layerIndex = layerIndex;
    _title = [title copy];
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
    if (parameters.count) [groups addObject:[[TextExposedGroup alloc] initWithLayerIndex:i title:layer.title parameters:parameters]];
  }
  return groups;
}
