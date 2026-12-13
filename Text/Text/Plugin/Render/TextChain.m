/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextChain.h"

@import ShaderSupport;

#import "TextInputs.h"
#import "TextShaderHost.h"

// How far past the reached box the layers run, in ems, for the round end of a
// label's tail or an extrusion past its handle.
static const CGFloat TextWorkMargin = 0.5;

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

// A layer's lanes: the host's, then each control's value, scaled by its
// factor at this moment (TextLayerMotion.h), a point moved from ems about the
// text box's centre into frame pixels and a colour into linear light.
static NSMutableData *TextLayerLanes(SSShader *shader, TextLayer *layer, const simd_float4 *host, TextScene *scene) {
  NSMutableData *lanes = [NSMutableData dataWithLength:shader.uniformCount * sizeof(simd_float4)];
  simd_float4 *values = lanes.mutableBytes;
  memcpy(values, host, TextHostLaneCount * sizeof(simd_float4));
  CGRect box = scene.layout.box;
  TextTiming timing = scene.state.timing;
  TextLayerMotion *motion = layer.motion;
  [shader.parameters enumerateObjectsUsingBlock:^(SSParameter *parameter, NSUInteger i, BOOL *__unused stop) {
    simd_float4 value = [layer valueForParameter:parameter];
    float factor = motion.isEmpty ? 1
                                  : (float)[motion factorForValue:parameter.name
                                                               at:timing.elapsed
                                                         duration:timing.duration
                                                             play:timing.play
                                                           weight:scene.holdWeight];
    if (parameter.kind == SSParameterFloat) value.x *= factor;
    if (parameter.kind == SSParameterPoint) value.xy *= factor;
    if (parameter.kind == SSParameterColor) value.w *= factor;
    if (parameter.kind == SSParameterPoint)
      value = (simd_float4){(float)(CGRectGetMidX(box) + value.x * scene.em), (float)(CGRectGetMidY(box) + value.y * scene.em), 0, 0};
    if (parameter.kind == SSParameterColor) value = TextLinearColour(value);
    values[TextHostLaneCount + i] = value;
  }];
  return lanes;
}

// Where the layers run, in the host's pixels: within reach of the text, its
// padded box and the points its layers declare, as the text moves, kept to
// the tile; the whole tile when a layer draws across the frame. Shading only
// there spares the frame's empty pixels, most of a 4K frame.
static CGRect TextWorkRegion(TextScene *_Nullable scene, TextInputs *_Nullable inputs, CGSize frame, CGRect image,
                             CGRect tile) {
  if (!scene || !inputs) return CGRectNull;
  for (TextLayer *layer in scene.state.look.layers)
    if (layer.drawsWholeFrame) return tile;
  CGFloat margin = TextWorkMargin * scene.em;
  CGRect reached = CGRectInset(TextReachedBox(scene.state, scene.layout), -margin, -margin);
  reached = CGRectUnion(reached, CGRectApplyAffineTransform(reached, scene.wholeTransform));
  // Inputs with no glyphs sit far off the frame and reach nothing.
  if (CGRectGetMinX(inputs.fieldFrame) > -1e5)
    reached = CGRectUnion(reached, CGRectApplyAffineTransform(inputs.fieldFrame, scene.inputsToFrame));
  CGFloat scaleX = CGRectGetWidth(image) / frame.width, scaleY = CGRectGetHeight(image) / frame.height;
  CGRect host = CGRectIntegral(CGRectMake(CGRectGetMinX(image) + CGRectGetMinX(reached) * scaleX,
                                          CGRectGetMinY(image) + CGRectGetMinY(reached) * scaleY,
                                          CGRectGetWidth(reached) * scaleX, CGRectGetHeight(reached) * scaleY));
  return CGRectIntersection(host, tile);
}

@implementation TextBackdrop

+ (instancetype)backdropWithTexture:(id<MTLTexture>)texture frame:(CGRect)frame {
  TextBackdrop *backdrop = [[self alloc] init];
  backdrop->_texture = texture;
  backdrop->_frame = frame;
  return backdrop;
}

@end

static BOOL TextShaderReadsStrokes(SSShader *shader) {
  return [shader textureIndexForName:@"iTextStroke"] != NSNotFound ||
         [shader textureIndexForName:@"iTextStrokeSegments"] != NSNotFound ||
         [shader textureIndexForName:@"iTextStrokeOwner"] != NSNotFound;
}

BOOL TextLookReadsStrokes(TextLook *look) {
  for (TextLayer *layer in look.layers)
    if (TextShaderReadsStrokes(SSTranspile(layer.source, TextShaderHost.host))) return YES;
  return NO;
}

BOOL TextLookReadsBackdrop(TextLook *look) {
  for (TextLayer *layer in look.layers)
    if ([SSTranspile(layer.source, TextShaderHost.host) textureIndexForName:@"iBackdrop"] != NSNotFound) return YES;
  return NO;
}

// One clear pixel standing in for the picture under the title when there is
// none, one per device.
static id<MTLTexture> TextNoBackdrop(RSMetal *metal) {
  static NSMutableDictionary<NSNumber *, id<MTLTexture>> *textures;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ textures = [NSMutableDictionary dictionary]; });
  @synchronized(textures) {
    NSNumber *key = @(metal.device.registryID);
    id<MTLTexture> texture = textures[key];
    if (!texture) {
      MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float
                                                                                           width:1
                                                                                          height:1
                                                                                       mipmapped:NO];
      descriptor.usage = MTLTextureUsageShaderRead;
      descriptor.storageMode = MTLStorageModeShared;
      texture = [metal.device newTextureWithDescriptor:descriptor];
      const uint16_t clear[4] = {0, 0, 0, 0};
      [texture replaceRegion:MTLRegionMake2D(0, 0, 1, 1) mipmapLevel:0 withBytes:clear bytesPerRow:sizeof clear];
      if (texture) textures[key] = texture;
    }
    return texture;
  }
}

BOOL TextEncodeScene(TextScene *scene, CGSize frame, CGRect image, CGRect tile, RSMetal *metal,
                     id<MTLCommandBuffer> commands, id<MTLTexture> output, TextBackdrop *backdrop, TextInputs **used,
                     BOOL *fresh, NSError **error) {
  *used = nil;
  *fresh = NO;
  if (frame.width <= 0 || frame.height <= 0) {
    if (error) *error = TextChainError(@"The GPU could not make room for the text.");
    return NO;
  }
  // Shapes are measured only for the layers that read them.
  NSMutableArray<SSShader *> *shaders = [NSMutableArray array];
  BOOL measureText = NO, measureSaid = NO, measureStrokes = NO;
  for (TextLayer *layer in scene.state.look.layers) {
    SSShader *shader = SSTranspile(layer.source, TextShaderHost.host);
    [shaders addObject:shader];
    measureText |= [shader textureIndexForName:@"iTextDistance"] != NSNotFound;
    measureSaid |= [shader textureIndexForName:@"iSaidDistance"] != NSNotFound;
    measureStrokes |= TextShaderReadsStrokes(shader);
  }
  TextInputs *inputs = nil;
  BOOL drawn = NO;
  if (scene && !(inputs = TextInputsFor(scene, frame, image, tile, metal, commands, measureText, measureSaid, measureStrokes, &drawn))) {
    if (error) *error = TextChainError(@"The text's glyphs could not be drawn and measured.");
    return NO;
  }
  CGRect work = TextWorkRegion(scene, inputs, frame, image, tile);
  // Nothing to draw still clears the output, through a single clear pixel.
  BOOL empty = CGRectIsNull(work) || CGRectGetWidth(work) < 1 || CGRectGetHeight(work) < 1;
  if (empty) work = CGRectMake(CGRectGetMinX(tile), CGRectGetMinY(tile), 1, 1);
  NSUInteger width = (NSUInteger)CGRectGetWidth(work), height = (NSUInteger)CGRectGetHeight(work);
  id<MTLTexture> current = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:width height:height forCommands:commands];
  id<MTLTexture> next = [metal scratchTextureWithFormat:MTLPixelFormatRGBA16Float width:width height:height forCommands:commands];
  if (!current || !next) {
    if (error) *error = TextChainError(@"The GPU could not make room for the text.");
    return NO;
  }
  TextClear(commands, current);
  if (scene && !empty) {
    CGFloat scaleX = CGRectGetWidth(image) / frame.width, scaleY = CGRectGetHeight(image) / frame.height;
    TextRenderPlacement placement = {frame,
                                     CGSizeMake(1 / scaleX, 1 / scaleY),
                                     CGPointMake((CGRectGetMinX(work) - CGRectGetMinX(image)) / scaleX,
                                                 (CGRectGetMinY(work) - CGRectGetMinY(image)) / scaleY),
                                     CGSizeMake(width, height),
                                     inputs.frame,
                                     CGSizeMake(inputs.shape.width, inputs.shape.height),
                                     inputs.fieldFrame,
                                     (CGFloat)inputs.fieldFactor,
                                     backdrop ? backdrop.frame : CGRectNull};
    simd_float4 host[TextHostLaneCount];
    TextFillHostLanes(host, scene, placement);
    MTLSamplerDescriptor *samplerDescriptor = [[MTLSamplerDescriptor alloc] init];
    samplerDescriptor.minFilter = samplerDescriptor.magFilter = MTLSamplerMinMagFilterLinear;
    id<MTLSamplerState> sampler = [metal.device newSamplerStateWithDescriptor:samplerDescriptor];
    SSPipelines *pipelines = TextPipelinesFor(metal.device);
    NSArray<TextLayer *> *layers = scene.state.look.layers;
    for (NSUInteger index = 0; index < layers.count; ++index) {
      TextLayer *layer = layers[index];
      SSShader *shader = shaders[index];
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
                       @"iTextInside" : inputs.insideField,
                       @"iSaidDistance" : inputs.saidField,
                       @"iTextStroke" : inputs.strokeField,
                       @"iTextStrokeSegments" : inputs.strokeSegments,
                       @"iTextStrokeOwner" : inputs.strokeOwner,
                       @"iBackdrop" : backdrop.texture ?: TextNoBackdrop(metal)
                     },
                     sampler);
      [encoder endEncoding];
      id<MTLTexture> swap = current;
      current = next;
      next = swap;
    }
  }
  simd_uint2 origin = {(unsigned)(CGRectGetMinX(work) - CGRectGetMinX(tile)), (unsigned)(CGRectGetMinY(work) - CGRectGetMinY(tile))};
  if (!RSEncodeCopy(metal, commands, current, output, origin)) {
    if (error) *error = TextChainError(@"The GPU could not draw into the output.");
    return NO;
  }
  *used = inputs;
  *fresh = drawn;
  TextInputsNoteRender(metal);
  return YES;
}

BOOL TextRenderScene(TextScene *scene, CGSize frame, CGRect image, CGRect tile, RSMetal *metal, id<MTLTexture> output,
                     TextBackdrop *backdrop, NSError **error) {
  id<MTLCommandBuffer> commands = [[metal nextQueue] commandBuffer];
  if (!commands) {
    if (error) *error = TextChainError(@"The GPU could not make room for the text.");
    return NO;
  }
  commands.label = @"Text Render";
  TextInputs *inputs = nil;
  BOOL fresh = NO;
  if (!TextEncodeScene(scene, frame, image, tile, metal, commands, output, backdrop, &inputs, &fresh, error)) return NO;
  [commands commit];
  [commands waitUntilCompleted];
  if (commands.status != MTLCommandBufferStatusCompleted) {
    if (error) *error = TextChainError(@"The GPU could not draw the text.");
    return NO;
  }
  if (fresh) TextInputsKeep(inputs);
  return YES;
}
