/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayer.h"

#import "TextLookJSON.h"
#import "TextShaderLibrary.h"

@implementation TextLayer {
  // The template's own symbol, which the shader's gives way to.
  NSString *_ownSymbol;
  NSString *_ownSource;
  NSMutableDictionary<NSString *, id> *_values;
  // The parameters parsed from the source they were read from.
  NSString *_parsedSource;
  NSArray<SSParameter *> *_parameters;
}

+ (instancetype)layerWithShader:(NSString *)identifier {
  TextLayer *layer = [[self alloc] init];
  layer->_shader = [identifier copy];
  layer->_values = [NSMutableDictionary dictionary];
  layer->_motion = TextLayerMotion.none;
  layer->_exposed = @[];
  return layer;
}

+ (instancetype)layerWithSource:(NSString *)source {
  TextLayer *layer = [[self alloc] init];
  layer->_ownSource = [source copy];
  layer->_values = [NSMutableDictionary dictionary];
  layer->_motion = TextLayerMotion.none;
  layer->_exposed = @[];
  return layer;
}

+ (instancetype)layerWithJSONObject:(id)object {
  if (![object isKindOfClass:NSDictionary.class]) return nil;
  id shader = object[@"shader"], source = object[@"source"], values = object[@"values"];
  TextLayer *layer = [source isKindOfClass:NSString.class]   ? [self layerWithSource:source]
                     : [shader isKindOfClass:NSString.class] ? [self layerWithShader:shader]
                                                             : nil;
  if ([values isKindOfClass:NSDictionary.class])
    [values enumerateKeysAndObjectsUsingBlock:^(id key, id value, BOOL *__unused stop) {
      if ([key isKindOfClass:NSString.class]) layer->_values[key] = value;
    }];
  if (layer) layer->_motion = [TextLayerMotion layerMotionWithJSONObject:object[@"motion"]];
  id exposed = object[@"expose"];
  id symbol = object[@"symbol"];
  if (layer && [symbol isKindOfClass:NSString.class] && [symbol length]) layer->_ownSymbol = [symbol copy];
  if (layer && [exposed isKindOfClass:NSArray.class]) {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (id name in exposed)
      if ([name isKindOfClass:NSString.class] && ![names containsObject:name]) [names addObject:name];
    layer->_exposed = names;
  }
  return layer;
}

- (id)copyWithZone:(NSZone *)zone {
  TextLayer *copy = [[TextLayer allocWithZone:zone] init];
  copy->_shader = _shader;
  copy->_ownSource = _ownSource;
  copy->_values = [_values mutableCopy];
  copy->_motion = _motion;
  copy->_exposed = _exposed;
  copy->_ownSymbol = _ownSymbol;
  return copy;
}

- (NSString *)source {
  return _ownSource ?: [TextShaderLibrary.shared sourceForShader:_shader ?: @""] ?: @"";
}

- (void)setOwnSource:(NSString *)source {
  _ownSource = [source copy];
  _shader = nil;
}

- (NSString *)symbol {
  return _ownSymbol ?: [TextShaderLibrary symbolInSource:self.source];
}

- (void)setSymbol:(NSString *)symbol {
  _ownSymbol = symbol.length ? [symbol copy] : nil;
}

- (NSString *)title {
  return _shader ? [TextShaderLibrary.shared titleForShader:_shader] : @"Shader";
}

- (BOOL)drawsWholeFrame {
  static NSRegularExpression *pattern;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    pattern = [NSRegularExpression regularExpressionWithPattern:@"^[ \\t]*//[ \\t]*#wholeframe\\b"
                                                        options:NSRegularExpressionAnchorsMatchLines
                                                          error:NULL];
  });
  NSString *source = self.source;
  return [pattern firstMatchInString:source options:0 range:NSMakeRange(0, source.length)] != nil;
}

- (NSArray<SSParameter *> *)parameters {
  NSString *source = self.source;
  @synchronized(self) {
    if (![_parsedSource isEqualToString:source]) {
      SSDirectives *directives = [SSDirectives directivesInSource:source];
      _parameters = directives.errors.count ? @[] : directives.parameters;
      _parsedSource = source;
    }
    return _parameters;
  }
}

// A stored value in its JSON form, read as the shader receives it.
static BOOL TextLayerReadValue(id stored, SSParameter *parameter, simd_float4 *value) {
  switch (parameter.kind) {
  case SSParameterFloat:
  case SSParameterInt:
  case SSParameterBool:
    if (![stored isKindOfClass:NSNumber.class]) return NO;
    *value = (simd_float4){[stored floatValue], 0, 0, 0};
    return YES;
  case SSParameterColor: {
    TextColour colour;
    if (!TextColourFromHex(stored, &colour)) return NO;
    *value = (simd_float4){(float)colour.red, (float)colour.green, (float)colour.blue, (float)colour.alpha};
    return YES;
  }
  case SSParameterPoint:
    if (![stored isKindOfClass:NSArray.class] || [stored count] != 2 || ![stored[0] isKindOfClass:NSNumber.class] ||
        ![stored[1] isKindOfClass:NSNumber.class])
      return NO;
    *value = (simd_float4){[stored[0] floatValue], [stored[1] floatValue], 0, 0};
    return YES;
  }
  return NO;
}

- (simd_float4)valueForParameter:(SSParameter *)parameter {
  simd_float4 value = parameter.defaultValue;
  if (TextLayerReadValue(_values[parameter.name], parameter, &value)) value = [parameter valueClamped:value];
  return value;
}

- (void)setValue:(simd_float4)value forParameter:(SSParameter *)parameter {
  value = [parameter valueClamped:value];
  switch (parameter.kind) {
  case SSParameterFloat:
    _values[parameter.name] = @(round(value.x * 10000) / 10000);
    break;
  case SSParameterInt:
    _values[parameter.name] = @((NSInteger)value.x);
    break;
  case SSParameterBool:
    _values[parameter.name] = @(value.x > 0.5f);
    break;
  case SSParameterColor:
    _values[parameter.name] = TextHexFromColour((TextColour){value.x, value.y, value.z, value.w});
    break;
  case SSParameterPoint:
    _values[parameter.name] = @[ @(round(value.x * 1000) / 1000), @(round(value.y * 1000) / 1000) ];
    break;
  }
}

- (simd_float4)valueNamed:(NSString *)name fallback:(simd_float4)fallback {
  for (SSParameter *parameter in self.parameters)
    if ([parameter.name isEqualToString:name]) return [self valueForParameter:parameter];
  return fallback;
}

- (NSDictionary<NSString *, id> *)JSONObject {
  NSMutableDictionary *json = [NSMutableDictionary dictionary];
  if (_ownSource) json[@"source"] = _ownSource;
  else if (_shader) json[@"shader"] = _shader;
  if (_values.count) json[@"values"] = [_values copy];
  json[@"motion"] = _motion.JSONObject;
  if (_exposed.count) json[@"expose"] = _exposed;
  if (_ownSymbol) json[@"symbol"] = _ownSymbol;
  return json;
}

@end
