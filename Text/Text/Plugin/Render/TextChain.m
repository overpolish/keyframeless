/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextChain.h"

@import ShaderSupport;

#import "TextRaster.h"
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

static id<MTLTexture> TextUploaded(id<MTLDevice> device, const uint8_t *bytes, NSUInteger width, NSUInteger height,
                                   MTLPixelFormat format, NSUInteger bytesPerPixel) {
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format
                                                                                       width:width
                                                                                      height:height
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageShaderRead;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> texture = [device newTextureWithDescriptor:descriptor];
  [texture replaceRegion:MTLRegionMake2D(0, 0, width, height) mipmapLevel:0 withBytes:bytes bytesPerRow:width * bytesPerPixel];
  return texture;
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
  if (scene) {
    CGFloat scaleX = CGRectGetWidth(image) / frame.width, scaleY = CGRectGetHeight(image) / frame.height;
    // The inputs cover where the glyphs land and as far around them as shapes
    // are measured, within reach of the tile. Drawing and uploading whole
    // frames cost 17 ms a frame at 4K.
    CGFloat reach = (TextInputReach + scene.state.look.outlineWidth) * scene.em;
    CGRect region = CGRectNull, glyphs = scene.glyphBounds;
    if (!CGRectIsNull(glyphs)) {
      CGRect grown = CGRectInset(glyphs, -reach, -reach);
      region = CGRectIntegral(CGRectMake(CGRectGetMinX(image) + grown.origin.x * scaleX,
                                         CGRectGetMinY(image) + grown.origin.y * scaleY, grown.size.width * scaleX,
                                         grown.size.height * scaleY));
      region = CGRectIntersection(region, CGRectInset(tile, -(reach + scene.em) * scaleX, -(reach + scene.em) * scaleY));
    }
    NSUInteger inputWidth = CGRectIsNull(region) ? 1 : (NSUInteger)CGRectGetWidth(region);
    NSUInteger inputHeight = CGRectIsNull(region) ? 1 : (NSUInteger)CGRectGetHeight(region);
    NSMutableData *shape = [NSMutableData dataWithLength:inputWidth * inputHeight * 4];
    NSMutableData *opacity = [NSMutableData dataWithLength:inputWidth * inputHeight * 4];
    NSMutableData *words = [NSMutableData dataWithLength:inputWidth * inputHeight];
    if (!CGRectIsNull(region) &&
        !TextRasterizeInputs(scene, frame, image, region, shape.mutableBytes, opacity.mutableBytes, words.mutableBytes)) {
      if (error) *error = TextChainError(@"The text's glyphs could not be drawn.");
      return NO;
    }
    // With no glyphs the inputs sit far off the frame, so every lookup
    // misses them.
    CGRect inputFrame = CGRectIsNull(region) ? CGRectMake(-1e6, -1e6, 1, 1)
                                             : CGRectMake((CGRectGetMinX(region) - CGRectGetMinX(image)) / scaleX,
                                                          (CGRectGetMinY(region) - CGRectGetMinY(image)) / scaleY,
                                                          CGRectGetWidth(region) / scaleX, CGRectGetHeight(region) / scaleY);
    id<MTLTexture> shapeTexture = TextUploaded(metal.device, shape.bytes, inputWidth, inputHeight, MTLPixelFormatRGBA8Unorm, 4);
    id<MTLTexture> opacityTexture = TextUploaded(metal.device, opacity.bytes, inputWidth, inputHeight, MTLPixelFormatRGBA8Unorm, 4);
    id<MTLTexture> wordTexture = TextUploaded(metal.device, words.bytes, inputWidth, inputHeight, MTLPixelFormatR8Unorm, 1);
    id<MTLTexture> textField = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:inputWidth height:inputHeight];
    BOOL said = scene.said.word != NSNotFound;
    id<MTLTexture> saidField =
        said ? [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:inputWidth height:inputHeight] : textField;
    float reachPixels = (float)(reach * scaleX);
    if (!shapeTexture || !opacityTexture || !wordTexture || !textField || !saidField ||
        !RSEncodeDistanceField(metal, commands, shapeTexture, opacityTexture, (simd_uint2){0, 1}, reachPixels, textField) ||
        (said && !RSEncodeDistanceField(metal, commands, shapeTexture, opacityTexture, (simd_uint2){2, 3}, reachPixels, saidField))) {
      if (error) *error = TextChainError(@"The GPU could not measure the text's shapes.");
      return NO;
    }
    TextRenderPlacement placement = {frame,
                                     CGSizeMake(1 / scaleX, 1 / scaleY),
                                     CGPointMake((CGRectGetMinX(tile) - CGRectGetMinX(image)) / scaleX,
                                                 (CGRectGetMinY(tile) - CGRectGetMinY(image)) / scaleY),
                                     CGSizeMake(width, height),
                                     inputFrame,
                                     CGSizeMake(inputWidth, inputHeight)};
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
                       @"iTextShape" : shapeTexture,
                       @"iTextOpacity" : opacityTexture,
                       @"iTextWords" : wordTexture,
                       @"iTextDistance" : textField,
                       @"iSaidDistance" : saidField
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
  return YES;
}
