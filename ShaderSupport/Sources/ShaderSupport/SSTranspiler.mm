/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 *
 * The GLSL to SPIR-V to Metal pipeline is adapted from Mirage's
 * KKGLSLTranspiler. glslang and SPIRV-Cross are used through their C
 * interfaces under their own licences (THIRD-PARTY-NOTICES.md).
 */

#import "SSShader_Private.h"

#import <CommonCrypto/CommonDigest.h>

#include <string>
#include <vector>

#include "glslang/Include/glslang_c_interface.h"
#include "glslang/Public/resource_limits_c.h"
#include "spirv_cross/spirv_cross_c.h"

// SPIRV-Cross emits the fragment alone; the full-screen quad that drives it
// is appended, its window-space position feeding gl_FragCoord.
static NSString *const SSVertexSource = @"\nstruct SSVertexOut { float4 position [[position]]; };\n"
                                         "vertex SSVertexOut ssVertex(uint vid [[vertex_id]]) {\n"
                                         "  float2 corners[4] = { float2(-1.0, -1.0), float2(-1.0, 1.0), "
                                         "float2(1.0, -1.0), float2(1.0, 1.0) };\n"
                                         "  SSVertexOut out; out.position = float4(corners[vid], 0.0, 1.0);\n"
                                         "  return out;\n}\n";

// SPIRV-Cross reports a binding it never assigned, for a resource the
// compiler stripped as unused, as all bits set. Binding that index would
// write far outside Metal's argument table, so it becomes NSNotFound.
static NSUInteger SSBinding(unsigned binding) {
  return binding == 0xFFFFFFFFu ? NSNotFound : binding;
}

// glslang's first error, as "ERROR: 0:<line>: <message>", moved into the
// shader's own lines.
static SSDiagnostic *SSFirstError(NSString *log) {
  static NSRegularExpression *pattern;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    pattern = [NSRegularExpression regularExpressionWithPattern:@"ERROR: (?:\\d+:)?(\\d+): (.*)" options:0 error:NULL];
  });
  NSTextCheckingResult *match = [pattern firstMatchInString:log options:0 range:NSMakeRange(0, log.length)];
  if (!match) {
    NSString *trimmed = [log stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return [[SSDiagnostic alloc] initWithLine:0 message:trimmed.length ? trimmed : @"The shader could not be compiled."];
  }
  NSUInteger line = (NSUInteger)[[log substringWithRange:[match rangeAtIndex:1]] integerValue];
  // glslang names the token it stopped at, as '' when it has none to name.
  NSString *message = [[log substringWithRange:[match rangeAtIndex:2]] stringByReplacingOccurrencesOfString:@"^'' :\\s*"
                                                                                                withString:@""
                                                                                                   options:NSRegularExpressionSearch
                                                                                                     range:NSMakeRange(0, [match rangeAtIndex:2].length)];
  message = [[message stringByReplacingOccurrencesOfString:@"\\s+" withString:@" " options:NSRegularExpressionSearch range:NSMakeRange(0, message.length)]
      stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
  return [[SSDiagnostic alloc] initWithLine:line >= SSWrapperLine ? 0 : line message:message];
}

static BOOL SSCompileToSPIRV(const std::string &glsl, std::vector<unsigned int> &spirv, SSShader *shader) {
  glslang_input_t input = {};
  input.language = GLSLANG_SOURCE_GLSL;
  input.stage = GLSLANG_STAGE_FRAGMENT;
  input.client = GLSLANG_CLIENT_VULKAN;
  input.client_version = GLSLANG_TARGET_VULKAN_1_0;
  input.target_language = GLSLANG_TARGET_SPV;
  input.target_language_version = GLSLANG_TARGET_SPV_1_0;
  input.code = glsl.c_str();
  input.default_version = 450;
  input.default_profile = GLSLANG_CORE_PROFILE;
  input.force_default_version_and_profile = 1;
  input.messages = (glslang_messages_t)(GLSLANG_MSG_SPV_RULES_BIT | GLSLANG_MSG_VULKAN_RULES_BIT);
  input.resource = glslang_default_resource();
  glslang_shader_t *compiled = glslang_shader_create(&input);
  if (!glslang_shader_preprocess(compiled, &input) || !glslang_shader_parse(compiled, &input)) {
    shader.error = SSFirstError(@(glslang_shader_get_info_log(compiled)));
    glslang_shader_delete(compiled);
    return NO;
  }
  glslang_program_t *program = glslang_program_create();
  glslang_program_add_shader(program, compiled);
  BOOL linked = glslang_program_link(program, GLSLANG_MSG_SPV_RULES_BIT | GLSLANG_MSG_VULKAN_RULES_BIT);
  if (linked) {
    glslang_program_SPIRV_generate(program, GLSLANG_STAGE_FRAGMENT);
    spirv.resize(glslang_program_SPIRV_get_size(program));
    glslang_program_SPIRV_get(program, spirv.data());
  } else {
    shader.error = SSFirstError(@(glslang_program_get_info_log(program)));
  }
  glslang_program_delete(program);
  glslang_shader_delete(compiled);
  return linked;
}

// Only the resources the shader reads are reported, so a host can skip making
// a texture no shader samples; the prelude declares every one for all.
static void SSReflect(spvc_compiler compiler, spvc_set active, SSShader *shader) {
  const char *entry = spvc_compiler_get_cleansed_entry_point_name(compiler, "main", SpvExecutionModelFragment);
  if (entry) shader.fragmentName = @(entry);
  spvc_resources resources = nullptr;
  if ((active ? spvc_compiler_create_shader_resources_for_active_variables(compiler, &resources, active)
              : spvc_compiler_create_shader_resources(compiler, &resources)) != SPVC_SUCCESS)
    return;
  const spvc_reflected_resource *list = nullptr;
  size_t count = 0;
  spvc_resources_get_resource_list_for_type(resources, SPVC_RESOURCE_TYPE_UNIFORM_BUFFER, &list, &count);
  if (count) shader.bufferIndex = SSBinding(spvc_compiler_msl_get_automatic_resource_binding(compiler, list[0].id));
  spvc_resources_get_resource_list_for_type(resources, SPVC_RESOURCE_TYPE_SAMPLED_IMAGE, &list, &count);
  for (size_t i = 0; i < count; ++i) {
    NSUInteger texture = SSBinding(spvc_compiler_msl_get_automatic_resource_binding(compiler, list[i].id));
    NSUInteger sampler = SSBinding(spvc_compiler_msl_get_automatic_resource_binding_secondary(compiler, list[i].id));
    if (texture != NSNotFound) [shader setTextureIndex:texture sampler:sampler forName:@(list[i].name)];
  }
}

static void SSCompileToMetal(const std::vector<unsigned int> &spirv, SSShader *shader) {
  spvc_context context = nullptr;
  spvc_context_create(&context);
  spvc_parsed_ir ir = nullptr;
  spvc_compiler compiler = nullptr;
  spvc_compiler_options options = nullptr;
  const char *msl = nullptr;
  if (spvc_context_parse_spirv(context, spirv.data(), spirv.size(), &ir) == SPVC_SUCCESS &&
      spvc_context_create_compiler(context, SPVC_BACKEND_MSL, ir, SPVC_CAPTURE_MODE_TAKE_OWNERSHIP, &compiler) ==
          SPVC_SUCCESS &&
      spvc_compiler_create_compiler_options(compiler, &options) == SPVC_SUCCESS) {
    spvc_compiler_options_set_uint(options, SPVC_COMPILER_OPTION_MSL_VERSION, 20300);
    spvc_compiler_options_set_uint(options, SPVC_COMPILER_OPTION_MSL_PLATFORM, SPVC_MSL_PLATFORM_MACOS);
    // Locals start at zero, as WebGL gives them, which golfed shaders rely on.
    spvc_compiler_options_set_uint(options, SPVC_COMPILER_OPTION_FORCE_ZERO_INITIALIZED_VARIABLES, 1);
    spvc_compiler_install_compiler_options(compiler, options);
    spvc_set active = nullptr;
    if (spvc_compiler_get_active_interface_variables(compiler, &active) == SPVC_SUCCESS)
      spvc_compiler_set_enabled_interface_variables(compiler, active);
    else
      active = nullptr;
    if (spvc_compiler_compile(compiler, &msl) == SPVC_SUCCESS && msl) {
      SSReflect(compiler, active, shader);
      shader.msl = [@(msl) stringByAppendingString:SSVertexSource];
    }
  }
  if (!shader.msl) shader.error = [[SSDiagnostic alloc] initWithLine:0 message:@(spvc_context_get_last_error_string(context))];
  spvc_context_destroy(context);
}

NSString *SSDigest(NSString *text) {
  NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
  unsigned char hash[CC_SHA256_DIGEST_LENGTH];
  CC_SHA256(data.bytes, (CC_LONG)data.length, hash);
  NSMutableString *hex = [NSMutableString stringWithCapacity:32];
  for (int i = 0; i < 16; ++i) [hex appendFormat:@"%02x", hash[i]];
  return hex;
}

static SSShader *SSTranspileUncached(NSString *source, SSHost *host) {
  // glslang keeps process-wide state, so compiles take turns.
  static NSLock *lock;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    glslang_initialize_process();
    lock = [[NSLock alloc] init];
  });
  SSShader *shader = [[SSShader alloc] init];
  SSDirectives *directives = [SSDirectives directivesInSource:source];
  shader.parameters = directives.parameters;
  shader.uniformCount = MAX(host.uniformCount + directives.parameters.count, (NSUInteger)1);
  if (directives.errors.count) {
    shader.error = directives.errors.firstObject;
    return shader;
  }
  std::string glsl = SSWrappedSource(directives, host).UTF8String;
  [lock lock];
  std::vector<unsigned int> spirv;
  if (SSCompileToSPIRV(glsl, spirv, shader)) SSCompileToMetal(spirv, shader);
  [lock unlock];
  if (shader.msl) shader.digest = SSDigest(shader.msl);
  return shader;
}

// An editing session compiles many short-lived variants, so only the most
// recent are kept, keyed by the host and the full source so no two shaders
// can share an entry.
static const NSUInteger SSCacheLimit = 64;

SSShader *SSTranspile(NSString *source, SSHost *host) {
  static NSMutableDictionary<NSString *, SSShader *> *cache;
  static NSMutableOrderedSet<NSString *> *recency;
  static NSLock *lock;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    cache = [NSMutableDictionary dictionary];
    recency = [NSMutableOrderedSet orderedSet];
    lock = [[NSLock alloc] init];
  });
  NSString *key = [NSString stringWithFormat:@"%@|%@", host.identity, source];
  [lock lock];
  SSShader *shader = cache[key];
  if (shader) {
    [recency removeObject:key];
    [recency addObject:key];
  }
  [lock unlock];
  if (shader) return shader;
  shader = SSTranspileUncached(source, host);
  [lock lock];
  cache[key] = shader;
  [recency removeObject:key];
  [recency addObject:key];
  while (recency.count > SSCacheLimit) {
    [cache removeObjectForKey:recency.firstObject];
    [recency removeObjectAtIndex:0];
  }
  [lock unlock];
  return shader;
}
