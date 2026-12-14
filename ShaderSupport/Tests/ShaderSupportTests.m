/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Directives read into controls, shaders wrapped and compiled with errors on
// the author's own lines, and compiled shaders drawing on the GPU with their
// lanes, coordinates and textures where the host put them.
#import <assert.h>

#import "ShaderSupport.h"

static SSHost *TestHost(void) {
  return [[SSHost alloc] initWithUniformCount:1
                                 declarations:@"#define iTime ssLanes[0].x\n"
                                               "void mark(float v) { ssMark = vec4(v, 0.0, 0.0, 1.0); }\n"
                          controlDeclarations:@{
                            @(SSParameterFloat) : @"#define $name_twice ($name * 2.0)",
                            @(SSParameterColor) : @"const int $name_index = $index;"
                          }
                                     textures:@[ @"iChannel0" ]
                                      outputs:@[ @"ssMark" ]
                                    fragCoord:@"gl_FragCoord.xy"];
}

static BOOL Near(float a, float b, float tolerance) {
  return fabsf(a - b) <= tolerance;
}

// Each kind reads its range, default, label and other attributes, and its
// uniform's line is blanked so every other line keeps its number.
static void testDirectivesDeclareControls(void) {
  NSString *source = @"// #float label=\"Amount\" min=0 max=2 default=0.5\n"
                      "uniform float uAmount; // how much\n"
                      "// #int min=1 max=8 default=3\n"
                      "\n"
                      "uniform int uCount;\n"
                      "// #bool default=true\n"
                      "uniform bool uOn;\n"
                      "// #color default=\"#ff8000\"\n"
                      "uniform vec3 uTint;\n"
                      "// #point osc space=box default=\"0, -1.5\"\n"
                      "uniform vec2 uTip;\n"
                      "// #1 is not a directive\n";
  SSDirectives *directives = [SSDirectives directivesInSource:source];
  assert(!directives.errors.count && directives.parameters.count == 5);
  SSParameter *amount = directives.parameters[0], *count = directives.parameters[1], *on = directives.parameters[2];
  SSParameter *tint = directives.parameters[3], *tip = directives.parameters[4];
  assert([amount.label isEqualToString:@"Amount"] && amount.maximum == 2 && amount.defaultValue.x == 0.5f && amount.line == 2);
  assert(count.kind == SSParameterInt && count.defaultValue.x == 3 && count.line == 5 && [count.label isEqualToString:@"uCount"]);
  assert(on.defaultValue.x == 1 && [tint.type isEqualToString:@"vec3"] && Near(tint.defaultValue.y, 128 / 255.0f, 1e-4f));
  assert(tip.defaultValue.y == -1.5f && [tip.attributes[@"space"] isEqualToString:@"box"] && tip.attributes[@"osc"]);
  NSArray<NSString *> *lines = [directives.strippedSource componentsSeparatedByString:@"\n"];
  assert(lines.count == 13 && !lines[1].length && !lines[4].length && [lines[0] hasPrefix:@"// #float"]);
  simd_float4 over = {5, 0, 0, 0}, between = {2.6f, 0, 0, 0};
  assert([amount valueClamped:over].x == 2 && [count valueClamped:between].x == 3);
}

// A malformed directive is reported on its own line, a mismatched or repeated
// uniform on the uniform's.
static void testDirectiveErrorsNameTheirLine(void) {
  SSDiagnostic *missing = [SSDirectives directivesInSource:@"void f() {}\n// #float\nfloat x;\n"].errors.firstObject;
  assert(missing.line == 2);
  SSDiagnostic *type = [SSDirectives directivesInSource:@"// #point\nuniform float uX;\n"].errors.firstObject;
  assert(type.line == 2 && [type.message containsString:@"float"]);
  SSDiagnostic *value = [SSDirectives directivesInSource:@"// #color default=red\nuniform vec4 uC;\n"].errors.firstObject;
  assert(value.line == 1);
  SSDiagnostic *twice = [SSDirectives directivesInSource:@"// #float\nuniform float u;\n// #float\nuniform float u;\n"]
                            .errors.firstObject;
  assert(twice.line == 4);
}

// A compile error lands on the author's line; one in the wrapper on none.
static void testErrorsLandOnTheAuthorsLine(void) {
  SSShader *broken = SSTranspile(@"void mainImage(out vec4 c, in vec2 p) {\n  c = vec4(1.0);\n  c.x = nope;\n}\n", TestHost());
  assert(!broken.msl && broken.error.line == 3 && [broken.error.message containsString:@"nope"]);
  SSShader *stray = SSTranspile(@"oops\nvoid mainImage(out vec4 c, in vec2 p) { c = vec4(1.0); }\n", TestHost());
  // glslang's empty token name and doubled spaces are cleaned away.
  assert(stray.error.line == 1 && [stray.error.message isEqualToString:@"syntax error, unexpected IDENTIFIER"]);
  SSShader *noEntry = SSTranspile(@"float f() { return 1.0; }\n", TestHost());
  assert(!noEntry.msl && noEntry.error.line == 0);
  SSShader *directive = SSTranspile(@"// #float default=x\nuniform float u;\n", TestHost());
  assert(!directive.msl && directive.error.line == 1);
}

// The same source for an equal host compiles once; textures a shader never
// samples bind nowhere.
static void testShadersAreKeptAndReflected(void) {
  NSString *source = @"void mainImage(out vec4 c, in vec2 p) { c = vec4(iTime); }\n";
  SSShader *first = SSTranspile(source, TestHost()), *again = SSTranspile(source, TestHost());
  assert(first.msl && first == again && first.bufferIndex != NSNotFound && first.uniformCount == 1);
  assert([first textureIndexForName:@"iChannel0"] == NSNotFound);
  SSShader *sampling = SSTranspile(@"void mainImage(out vec4 c, in vec2 p) { c = texture(iChannel0, p); }\n", TestHost());
  assert([sampling textureIndexForName:@"iChannel0"] != NSNotFound && [sampling samplerIndexForName:@"iChannel0"] != NSNotFound);
}

// Drawn into a 4 by 2 target, the shader sees the host's lane, its controls'
// values and the host's forms of them by kind, Metal's pixel centres as
// gl_FragCoord, and the bound texture; the host's output lands over its own
// target where the shader writes it and leaves the rest as it was.
static void testShadersDrawWithTheirInputs(void) {
  id<MTLDevice> device = MTLCreateSystemDefaultDevice();
  assert(device);
  NSString *source = @"// #float default=0.25\n"
                      "uniform float uAmount;\n"
                      "// #color default=\"#000000\"\n"
                      "uniform vec4 uTint;\n"
                      "void mainImage(out vec4 c, in vec2 p) {\n"
                      "  vec4 t = texture(iChannel0, vec2(0.5));\n"
                      "  c = vec4(p.x / 4.0, iTime + float(uTint_index), uAmount_twice + uTint.g, t.r);\n"
                      "  if (p.x < 2.0) mark(0.5);\n"
                      "}\n";
  SSShader *shader = SSTranspile(source, TestHost());
  assert(shader.msl && shader.uniformCount == 3);
  SSPipelines *pipelines = [[SSPipelines alloc] initWithDevice:device];
  NSString *problem = nil;
  NSArray *formats = @[ @(MTLPixelFormatRGBA32Float), @(MTLPixelFormatR8Unorm) ];
  id<MTLRenderPipelineState> pipeline = [pipelines pipelineForShader:shader formats:formats error:&problem];
  assert(pipeline && !problem);
  assert([pipelines pipelineForShader:shader formats:formats error:NULL] == pipeline);
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA32Float
                                                                                       width:4
                                                                                      height:2
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> target = [device newTextureWithDescriptor:descriptor];
  descriptor.pixelFormat = MTLPixelFormatR8Unorm;
  id<MTLTexture> marks = [device newTextureWithDescriptor:descriptor];
  uint8_t before[8] = {64, 64, 64, 64, 64, 64, 64, 64};
  [marks replaceRegion:MTLRegionMake2D(0, 0, 4, 2) mipmapLevel:0 withBytes:before bytesPerRow:4];
  descriptor.pixelFormat = MTLPixelFormatRGBA32Float;
  descriptor.width = descriptor.height = 1;
  id<MTLTexture> input = [device newTextureWithDescriptor:descriptor];
  float red[4] = {0.75f, 0, 0, 1};
  [input replaceRegion:MTLRegionMake2D(0, 0, 1, 1) mipmapLevel:0 withBytes:red bytesPerRow:sizeof(red)];
  id<MTLSamplerState> sampler = [device newSamplerStateWithDescriptor:[[MTLSamplerDescriptor alloc] init]];
  id<MTLCommandBuffer> commands = [[device newCommandQueue] commandBuffer];
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = target;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  pass.colorAttachments[1].texture = marks;
  pass.colorAttachments[1].loadAction = MTLLoadActionLoad;
  pass.colorAttachments[1].storeAction = MTLStoreActionStore;
  id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
  simd_float4 lanes[3] = {{0.5f, 0, 0, 0}, shader.parameters[0].defaultValue, {0, 0.125f, 0, 1}};
  SSEncodeShader(encoder, pipeline, shader, lanes, @{@"iChannel0" : input}, sampler);
  [encoder endEncoding];
  [commands commit];
  [commands waitUntilCompleted];
  float pixels[2][4][4];
  [target getBytes:pixels bytesPerRow:4 * 4 * sizeof(float) fromRegion:MTLRegionMake2D(0, 0, 4, 2) mipmapLevel:0];
  assert(Near(pixels[0][0][0], 0.125f, 1e-5f) && Near(pixels[1][3][0], 0.875f, 1e-5f));
  assert(Near(pixels[0][1][1], 1.5f, 1e-5f) && Near(pixels[0][1][2], 0.625f, 1e-5f) && Near(pixels[1][2][3], 0.75f, 1e-5f));
  uint8_t marked[2][4];
  [marks getBytes:marked bytesPerRow:4 fromRegion:MTLRegionMake2D(0, 0, 4, 2) mipmapLevel:0];
  assert(abs(marked[0][0] - 128) <= 1 && abs(marked[1][1] - 128) <= 1 && marked[0][2] == 64 && marked[1][3] == 64);
}

int main(void) {
  @autoreleasepool {
    testDirectivesDeclareControls();
    testDirectiveErrorsNameTheirLine();
    testErrorsLandOnTheAuthorsLine();
    testShadersAreKeptAndReflected();
    testShadersDrawWithTheirInputs();
    puts("ShaderSupportTests passed");
  }
  return 0;
}
