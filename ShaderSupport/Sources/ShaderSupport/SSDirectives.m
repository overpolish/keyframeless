/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "SSDirectives.h"

@interface SSParameter ()
@property(nonatomic) SSParameterKind kind;
@property(nonatomic, copy) NSString *name, *label;
@property(nonatomic) float minimum, maximum;
@property(nonatomic) simd_float4 defaultValue;
@property(nonatomic, copy) NSDictionary<NSString *, NSString *> *attributes;
@property(nonatomic) NSUInteger line;
@property(nonatomic, copy) NSString *type;
@end

@implementation SSParameter

- (simd_float4)valueClamped:(simd_float4)value {
  switch (self.kind) {
  case SSParameterFloat:
    return (simd_float4){simd_clamp(value.x, self.minimum, self.maximum), 0, 0, 0};
  case SSParameterInt:
    return (simd_float4){roundf(simd_clamp(value.x, self.minimum, self.maximum)), 0, 0, 0};
  case SSParameterBool:
    return (simd_float4){value.x > 0.5f ? 1 : 0, 0, 0, 0};
  case SSParameterColor:
    return simd_clamp(value, 0, 1);
  case SSParameterPoint:
    return (simd_float4){value.x, value.y, 0, 0};
  }
  return value;
}

@end

@implementation SSDiagnostic

- (instancetype)initWithLine:(NSUInteger)line message:(NSString *)message {
  if ((self = [super init])) {
    _line = line;
    _message = [message copy];
  }
  return self;
}

@end

static NSDictionary<NSString *, NSNumber *> *SSKinds(void) {
  return @{
    @"float" : @(SSParameterFloat),
    @"int" : @(SSParameterInt),
    @"bool" : @(SSParameterBool),
    @"color" : @(SSParameterColor),
    @"point" : @(SSParameterPoint)
  };
}

static NSRegularExpression *SSPattern(NSString *pattern) {
  return [NSRegularExpression regularExpressionWithPattern:pattern options:0 error:NULL];
}

// `key=value`, `key="quoted value"` or a bare `flag`.
static NSDictionary<NSString *, NSString *> *SSAttributes(NSString *text) {
  static NSRegularExpression *pattern;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ pattern = SSPattern(@"([A-Za-z_][\\w-]*)(?:=(?:\"([^\"]*)\"|(\\S+)))?"); });
  NSMutableDictionary<NSString *, NSString *> *attributes = [NSMutableDictionary dictionary];
  for (NSTextCheckingResult *match in [pattern matchesInString:text options:0 range:NSMakeRange(0, text.length)]) {
    NSString *key = [text substringWithRange:[match rangeAtIndex:1]];
    NSRange quoted = [match rangeAtIndex:2], bare = [match rangeAtIndex:3];
    attributes[key] = quoted.location != NSNotFound ? [text substringWithRange:quoted]
                      : bare.location != NSNotFound ? [text substringWithRange:bare]
                                                    : @"";
  }
  return attributes;
}

static BOOL SSNumber(NSString *text, float *number) {
  NSScanner *scanner = [NSScanner scannerWithString:text ?: @""];
  float value = 0;
  if (!text.length || ![scanner scanFloat:&value] || !scanner.isAtEnd || !isfinite(value)) return NO;
  *number = value;
  return YES;
}

static BOOL SSColour(NSString *text, simd_float4 *colour) {
  NSString *digits = [text hasPrefix:@"#"] ? [text substringFromIndex:1] : text;
  if (digits.length != 6 && digits.length != 8) return NO;
  unsigned long long value = 0;
  NSScanner *scanner = [NSScanner scannerWithString:digits];
  if (![scanner scanHexLongLong:&value] || !scanner.isAtEnd) return NO;
  if (digits.length == 6) value = value << 8 | 0xff;
  *colour = (simd_float4){(value >> 24 & 0xff) / 255.0f, (value >> 16 & 0xff) / 255.0f, (value >> 8 & 0xff) / 255.0f,
                          (value & 0xff) / 255.0f};
  return YES;
}

static BOOL SSTypeFits(SSParameterKind kind, NSString *type) {
  switch (kind) {
  case SSParameterFloat:
  case SSParameterInt:
  case SSParameterBool:
    return [@[ @"float", @"int", @"bool" ] containsObject:type];
  case SSParameterColor:
    return [type isEqualToString:@"vec4"] || [type isEqualToString:@"vec3"];
  case SSParameterPoint:
    return [type isEqualToString:@"vec2"];
  }
  return NO;
}

// A parameter's default and range from its attributes, or nil with `error`
// set when one is malformed.
static SSParameter *SSParameterFrom(SSParameterKind kind, NSDictionary<NSString *, NSString *> *attributes,
                                    NSString **error) {
  SSParameter *parameter = [[SSParameter alloc] init];
  parameter.kind = kind;
  parameter.attributes = attributes;
  float minimum = 0, maximum = kind == SSParameterInt ? 10 : 1;
  if ((attributes[@"min"] && !SSNumber(attributes[@"min"], &minimum)) ||
      (attributes[@"max"] && !SSNumber(attributes[@"max"], &maximum))) {
    *error = @"min= and max= take numbers.";
    return nil;
  }
  if (maximum < minimum) {
    *error = @"max= is below min=.";
    return nil;
  }
  parameter.minimum = minimum;
  parameter.maximum = maximum;
  NSString *given = attributes[@"default"];
  simd_float4 value = kind == SSParameterColor ? (simd_float4){1, 1, 1, 1} : (simd_float4){minimum, 0, 0, 0};
  if (kind == SSParameterBool || kind == SSParameterPoint) value = 0;
  if (given) {
    BOOL valid = YES;
    float x = 0, y = 0;
    switch (kind) {
    case SSParameterFloat:
    case SSParameterInt:
      valid = SSNumber(given, &x);
      value.x = x;
      break;
    case SSParameterBool:
      valid = [@[ @"true", @"false", @"1", @"0", @"on", @"off" ] containsObject:given];
      value.x = [@[ @"true", @"1", @"on" ] containsObject:given] ? 1 : 0;
      break;
    case SSParameterColor:
      valid = SSColour(given, &value);
      break;
    case SSParameterPoint: {
      NSArray<NSString *> *parts = [given componentsSeparatedByString:@","];
      NSCharacterSet *space = NSCharacterSet.whitespaceCharacterSet;
      valid = parts.count == 2 && SSNumber([parts[0] stringByTrimmingCharactersInSet:space], &x) &&
              SSNumber([parts[1] stringByTrimmingCharactersInSet:space], &y);
      value.x = x;
      value.y = y;
      break;
    }
    }
    if (!valid) {
      *error = kind == SSParameterColor   ? @"A colour's default= is a hex colour like \"#ffcc00\"."
               : kind == SSParameterPoint ? @"A point's default= is two numbers like \"0.5,0.5\"."
               : kind == SSParameterBool  ? @"A switch's default= is true or false."
                                          : @"default= takes a number.";
      return nil;
    }
  }
  parameter.defaultValue = [parameter valueClamped:value];
  return parameter;
}

@implementation SSDirectives

+ (instancetype)directivesInSource:(NSString *)source {
  static NSRegularExpression *directive, *uniform;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    directive = SSPattern(@"^\\s*//\\s*#([a-z]+)\\b(.*)$");
    // A trailing comment is allowed after the declaration.
    uniform = SSPattern(@"^\\s*uniform\\s+(\\w+)\\s+(\\w+)\\s*;\\s*(//.*|/\\*.*\\*/\\s*)?$");
  });
  SSDirectives *result = [[SSDirectives alloc] init];
  NSMutableArray<NSString *> *lines = [[source componentsSeparatedByString:@"\n"] mutableCopy];
  NSMutableArray<SSParameter *> *parameters = [NSMutableArray array];
  NSMutableArray<SSDiagnostic *> *errors = [NSMutableArray array];
  NSMutableSet<NSString *> *names = [NSMutableSet set];
  NSDictionary<NSString *, NSNumber *> *kinds = SSKinds();
  for (NSUInteger i = 0; i < lines.count; ++i) {
    NSString *line = lines[i];
    NSTextCheckingResult *match = [directive firstMatchInString:line options:0 range:NSMakeRange(0, line.length)];
    NSNumber *kind = match ? kinds[[line substringWithRange:[match rangeAtIndex:1]]] : nil;
    if (!kind) continue;
    NSString *kindName = [line substringWithRange:[match rangeAtIndex:1]];
    NSUInteger target = i + 1;
    while (target < lines.count &&
           ![lines[target] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet].length)
      ++target;
    NSString *declaration = target < lines.count ? lines[target] : @"";
    NSTextCheckingResult *declared = [uniform firstMatchInString:declaration
                                                         options:0
                                                           range:NSMakeRange(0, declaration.length)];
    if (!declared) {
      [errors addObject:[[SSDiagnostic alloc]
                            initWithLine:i + 1
                                 message:[NSString stringWithFormat:@"#%@ needs a uniform declared on the next line.",
                                                                    kindName]]];
      continue;
    }
    NSString *type = [declaration substringWithRange:[declared rangeAtIndex:1]];
    NSString *name = [declaration substringWithRange:[declared rangeAtIndex:2]];
    NSString *problem = nil;
    SSParameter *parameter =
        SSParameterFrom((SSParameterKind)kind.integerValue, SSAttributes([line substringWithRange:[match rangeAtIndex:2]]),
                        &problem);
    // A malformed attribute is the directive's fault; the rest the uniform's.
    NSUInteger problemLine = problem ? i : target;
    if (!problem && !SSTypeFits((SSParameterKind)kind.integerValue, type))
      problem = [NSString stringWithFormat:@"#%@ cannot feed a %@ uniform.", kindName, type];
    if (!problem && [names containsObject:name]) problem = [NSString stringWithFormat:@"%@ is declared twice.", name];
    if (!problem && parameters.count == SSParameterLimit)
      problem = [NSString stringWithFormat:@"A shader declares at most %lu controls.", (unsigned long)SSParameterLimit];
    if (problem) {
      [errors addObject:[[SSDiagnostic alloc] initWithLine:problemLine + 1 message:problem]];
      continue;
    }
    parameter.name = name;
    parameter.label = parameter.attributes[@"label"].length ? parameter.attributes[@"label"] : name;
    parameter.line = target + 1;
    parameter.type = type;
    [names addObject:name];
    [parameters addObject:parameter];
    lines[target] = @"";
    i = target;
  }
  result->_parameters = [parameters copy];
  result->_errors = [errors copy];
  result->_strippedSource = [lines componentsJoinedByString:@"\n"];
  return result;
}

@end
