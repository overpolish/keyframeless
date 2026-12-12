/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextChain.h"

@import ShaderSupport;

#import "TextInputs.h"
#import "TextShaderHost.h"

static NSError *TextChainError(NSString *description) {
  return [NSError errorWithDomain:@"TextRender" code:1 userInfo:@{NSLocalizedDescriptionKey : description}];
}

// Compiled shaders are kept per GPU for the whole process.
static SSPipelines *TextPipelinesFor(id<MTLDevice> device) {
  static NSMutableDictionary<NSNumber *, SSPipelines *> *pipelines;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ pipelines = [NSMutableDictionary dictionary]; });
  @synchronized(pipelines) {
    SSPipelines *each = pipelines[@(device.registryID)];
    if (!each) pipelines[@(device.registryID)] = each = [[SSPipelines alloc] initWithDevice:device];
    return each;
  }
}

static void TextClear(id<MTLCommandBuffer> commands, id<MTLTexture> texture) {
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = texture;
  pass.colorAttachments[0].loadAction = MTLLoadActionClear;
  pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  [[commands renderCommandEncoderWithDescriptor:pass] endEncoding];
}

// A layer's lanes: the host's, then each control's value, a point moved from
// ems about the text box's centre into frame pixels and a colour into linear
// light.
static NSMutableData *TextLayerLanes(SSShader *shader, TextLayer *layer, const simd_float4 *host, TextScene *scene) {
  NSMutableData *lanes = [NSMutableData dataWithLength:shader.uniformCount * sizeof(simd_float4)];
  simd_float4 *values = lanes.mutableBytes;
  memcpy(values, host, TextHostLaneCount * sizeof(simd_float4));
  CGRect box = scene.layout.box;
  [shader.parameters enumerateObjectsUsingBlock:^(SSParameter *parameter, NSUInteger i, BOOL *__unused stop) {
    simd_float4 value = [layer valueForParameter:parameter];
    if (parameter.kind == SSParameterPoint)
      value = (simd_float4){(float)(CGRectGetMidX(box) + value.x * scene.em), (float)(CGRectGetMidY(box) + value.y * scene.em), 0, 0};
    if (parameter.kind == SSParameterColor) value = TextLinearColour(value);
    values[TextHostLaneCount + i] = value;
  }];
  return lanes;
}

BOOL TextRenderScene(TextScene *scene, CGSize frame, CGRect image, CGRect tile, RSMetal *metal, id<MTLTexture> output,
                     NSError **error) {
  NSUInteger width = output.width, height = output.height;
  id<MTLTexture> current = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:width height:height];
  id<MTLTexture> next = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:width height:height];
  id<MTLCommandBuffer> commands = [metal.queue commandBuffer];
  if (!current || !next || !commands || frame.width <= 0 || frame.height <= 0) {
    if (error) *error = TextChainError(@"The GPU could not make room for the text.");
    return NO;
  }
  commands.label = @"Text Render";
  TextClear(commands, current);
  TextInputs *inputs = nil;
  BOOL fresh = NO;
  if (scene) {
    CGFloat scaleX = CGRectGetWidth(image) / frame.width, scaleY = CGRectGetHeight(image) / frame.height;
    inputs = TextInputsFor(scene, frame, image, tile, metal, commands, &fresh);
    if (!inputs) {
      if (error) *error = TextChainError(@"The text's glyphs could not be drawn and measured.");
      return NO;
    }
    TextRenderPlacement placement = {frame,
                                     CGSizeMake(1 / scaleX, 1 / scaleY),
                                     CGPointMake((CGRectGetMinX(tile) - CGRectGetMinX(image)) / scaleX,
                                                 (CGRectGetMinY(tile) - CGRectGetMinY(image)) / scaleY),
                                     CGSizeMake(width, height),
                                     inputs.frame,
                                     CGSizeMake(inputs.shape.width, inputs.shape.height)};
    simd_float4 host[TextHostLaneCount];
    TextFillHostLanes(host, scene, placement);
    MTLSamplerDescriptor *samplerDescriptor = [[MTLSamplerDescriptor alloc] init];
    samplerDescriptor.minFilter = samplerDescriptor.magFilter = MTLSamplerMinMagFilterLinear;
    id<MTLSamplerState> sampler = [metal.device newSamplerStateWithDescriptor:samplerDescriptor];
    SSPipelines *pipelines = TextPipelinesFor(metal.device);
    for (TextLayer *layer in scene.state.look.layers) {
      SSShader *shader = SSTranspile(layer.source, TextShaderHost.host);
      id<MTLRenderPipelineState> pipeline = [pipelines pipelineForShader:shader format:MTLPixelFormatRGBA16Float error:NULL];
      if (!pipeline) continue;
      MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
      pass.colorAttachments[0].texture = next;
      pass.colorAttachments[0].loadAction = MTLLoadActionDontCare;
      pass.colorAttachments[0].storeAction = MTLStoreActionStore;
      id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
      encoder.label = layer.title;
      NSMutableData *lanes = TextLayerLanes(shader, layer, host, scene);
      SSEncodeShader(encoder, pipeline, shader, lanes.bytes,
                     @{
                       @"iChannel0" : current,
                       @"iTextShape" : inputs.shape,
                       @"iTextOpacity" : inputs.opacity,
                       @"iTextWords" : inputs.words,
                       @"iTextDistance" : inputs.textField,
                       @"iSaidDistance" : inputs.saidField
                     },
                     sampler);
      [encoder endEncoding];
      id<MTLTexture> swap = current;
      current = next;
      next = swap;
    }
  }
  if (!RSEncodeCopy(metal, commands, current, output)) {
    if (error) *error = TextChainError(@"The GPU could not draw into the output.");
    return NO;
  }
  [commands commit];
  [commands waitUntilCompleted];
  if (commands.status != MTLCommandBufferStatusCompleted) {
    if (error) *error = TextChainError(@"The GPU could not draw the text.");
    return NO;
  }
  if (fresh) TextInputsKeep(inputs);
  return YES;
}
