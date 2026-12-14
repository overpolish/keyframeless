/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "SSShader_Private.h"

@implementation SSHost

- (instancetype)initWithUniformCount:(NSUInteger)uniformCount
                        declarations:(NSString *)declarations
                 controlDeclarations:(NSDictionary<NSNumber *, NSString *> *)controlDeclarations
                            textures:(NSArray<NSString *> *)textures
                             outputs:(NSArray<NSString *> *)outputs
                           fragCoord:(NSString *)fragCoord {
  if ((self = [super init])) {
    _uniformCount = uniformCount;
    _declarations = [declarations copy];
    _controlDeclarations = [controlDeclarations copy];
    _textures = [textures copy];
    _outputs = [outputs copy];
    _fragCoord = [fragCoord copy];
    NSMutableString *perKind = [NSMutableString string];
    for (NSNumber *kind in [controlDeclarations.allKeys sortedArrayUsingSelector:@selector(compare:)])
      [perKind appendFormat:@"%@\n%@\n", kind, controlDeclarations[kind]];
    _identity = SSDigest([NSString stringWithFormat:@"%lu\n%@\n%@\n%@\n%@\n%@", (unsigned long)uniformCount, declarations,
                                                    perKind, [textures componentsJoinedByString:@","],
                                                    [outputs componentsJoinedByString:@","], fragCoord]);
  }
  return self;
}

@end

@implementation SSShader {
  NSMutableDictionary<NSString *, NSArray<NSNumber *> *> *_bindings;
}

- (instancetype)init {
  if ((self = [super init])) {
    _vertexName = @"ssVertex";
    _fragmentName = @"main0";
    _parameters = @[];
    _bufferIndex = NSNotFound;
    _bindings = [NSMutableDictionary dictionary];
  }
  return self;
}

- (void)setTextureIndex:(NSUInteger)texture sampler:(NSUInteger)sampler forName:(NSString *)name {
  _bindings[name] = @[ @(texture), @(sampler) ];
}

- (NSUInteger)textureIndexForName:(NSString *)name {
  NSArray<NSNumber *> *binding = _bindings[name];
  return binding ? binding[0].unsignedIntegerValue : NSNotFound;
}

- (NSUInteger)samplerIndexForName:(NSString *)name {
  NSArray<NSNumber *> *binding = _bindings[name];
  return binding ? binding[1].unsignedIntegerValue : NSNotFound;
}

@end

// A control's lane read as the type its uniform was declared with.
static NSString *SSLaneRead(SSParameter *parameter, NSUInteger lane) {
  NSString *slot = [NSString stringWithFormat:@"ssLanes[%lu]", (unsigned long)lane], *type = parameter.type;
  if ([type isEqualToString:@"int"]) return [NSString stringWithFormat:@"int(%@.x)", slot];
  if ([type isEqualToString:@"bool"]) return [NSString stringWithFormat:@"(%@.x > 0.5)", slot];
  if ([type isEqualToString:@"vec4"]) return slot;
  if ([type isEqualToString:@"vec3"]) return [slot stringByAppendingString:@".rgb"];
  if ([type isEqualToString:@"vec2"]) return [slot stringByAppendingString:@".xy"];
  return [slot stringByAppendingString:@".x"];
}

NSString *SSWrappedSource(SSDirectives *directives, SSHost *host) {
  NSUInteger lanes = MAX(host.uniformCount + directives.parameters.count, (NSUInteger)1);
  NSMutableString *glsl = [NSMutableString string];
  [glsl appendFormat:@"#line %lu\n", (unsigned long)SSWrapperLine];
  [glsl appendFormat:@"layout(std140, set = 0, binding = 0) uniform SSBlock { vec4 ssLanes[%lu]; };\n",
                     (unsigned long)lanes];
  [host.textures enumerateObjectsUsingBlock:^(NSString *name, NSUInteger i, BOOL *__unused stop) {
    [glsl appendFormat:@"layout(set = 0, binding = %lu) uniform sampler2D %@;\n", (unsigned long)i + 1, name];
  }];
  [host.outputs enumerateObjectsUsingBlock:^(NSString *name, NSUInteger i, BOOL *__unused stop) {
    [glsl appendFormat:@"layout(location = %lu) out vec4 %@;\n", (unsigned long)i + 1, name];
  }];
  NSArray<NSString *> *lines = [directives.strippedSource componentsSeparatedByString:@"\n"];
  [directives.parameters enumerateObjectsUsingBlock:^(SSParameter *parameter, NSUInteger i, BOOL *__unused stop) {
    [glsl appendFormat:@"#define %@ %@\n", parameter.name, SSLaneRead(parameter, host.uniformCount + i)];
  }];
  [glsl appendString:host.declarations];
  [directives.parameters enumerateObjectsUsingBlock:^(SSParameter *parameter, NSUInteger i, BOOL *__unused stop) {
    NSString *form = host.controlDeclarations[@(parameter.kind)];
    if (!form) return;
    form = [form stringByReplacingOccurrencesOfString:@"$name" withString:parameter.name];
    form = [form stringByReplacingOccurrencesOfString:@"$index" withString:[NSString stringWithFormat:@"%lu", (unsigned long)i]];
    [glsl appendFormat:@"\n%@\n", form];
  }];
  [glsl appendString:@"\n#line 1\n"];
  [glsl appendString:[lines componentsJoinedByString:@"\n"]];
  [glsl appendFormat:@"\n#line %lu\n", (unsigned long)SSWrapperLine + 1];
  NSMutableString *cleared = [NSMutableString string];
  for (NSString *name in host.outputs) [cleared appendFormat:@"  %@ = vec4(0.0);\n", name];
  [glsl appendFormat:@"layout(location = 0) out vec4 ssFragColor;\n"
                      "void main() {\n"
                      "%@"
                      "  vec4 ssColour = vec4(0.0);\n"
                      "  mainImage(ssColour, %@);\n"
                      "  ssFragColor = ssColour;\n"
                      "}\n",
                     cleared, host.fragCoord];
  return glsl;
}
