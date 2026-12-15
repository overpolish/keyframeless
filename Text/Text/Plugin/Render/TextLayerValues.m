/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextLayerValues.h"

NSMutableData *TextLayerLanes(SSShader *shader, TextLayer *layer, const simd_float4 *host, TextScene *scene) {
  NSMutableData *lanes = [NSMutableData dataWithLength:shader.uniformCount * sizeof(simd_float4)];
  simd_float4 *values = lanes.mutableBytes;
  memcpy(values, host, TextHostLaneCount * sizeof(simd_float4));
  CGRect box = scene.layout.box;
  TextTiming timing = scene.state.timing;
  TextMotionPlay play = {timing.play.in && !scene.revealsWords, timing.play.out};
  TextLayerMotion *motion = layer.motion;
  [shader.parameters enumerateObjectsUsingBlock:^(SSParameter *parameter, NSUInteger i, BOOL *__unused stop) {
    simd_float4 value = [layer valueForParameter:parameter];
    float factor = motion.isEmpty ? 1
                                  : (float)[motion factorForValue:parameter.name
                                                               at:timing.elapsed
                                                         duration:timing.duration
                                                             play:play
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

static id<MTLTexture> TextFactorTexture(id<MTLDevice> device, const float *factors, NSUInteger width, NSUInteger height) {
  MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR32Float
                                                                                       width:width
                                                                                      height:height
                                                                                   mipmapped:NO];
  descriptor.usage = MTLTextureUsageShaderRead;
  descriptor.storageMode = MTLStorageModeShared;
  id<MTLTexture> texture = [device newTextureWithDescriptor:descriptor];
  [texture replaceRegion:MTLRegionMake2D(0, 0, width, height) mipmapLevel:0 withBytes:factors bytesPerRow:width * sizeof(float)];
  return texture;
}

// One texel, one per device, for layers whose words all take the lanes'
// values: it holds no rows of factors, so every factor reads 1.
static id<MTLTexture> TextNoWordFactors(id<MTLDevice> device) {
  static NSMutableDictionary<NSNumber *, id<MTLTexture>> *textures;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ textures = [NSMutableDictionary dictionary]; });
  @synchronized(textures) {
    NSNumber *key = @(device.registryID);
    if (!textures[key]) {
      const float none = 0;
      textures[key] = TextFactorTexture(device, &none, 1, 1);
    }
    return textures[key];
  }
}

id<MTLTexture> TextLayerWordFactors(id<MTLDevice> device, SSShader *shader, TextLayer *layer, TextScene *scene) {
  NSUInteger words = scene.layout.words.count, controls = shader.parameters.count;
  TextLayerMotion *motion = layer.motion;
  BOOL own = motion.words.count > 0;
  if (!(own || (scene.revealsWords && motion.in.count)) || !words || !controls) return TextNoWordFactors(device);
  double exposure = scene.state.timing.exposure;
  NSMutableData *data = [NSMutableData dataWithLength:words * controls * 2 * sizeof(float)];
  float *factors = data.mutableBytes;
  for (NSUInteger control = 0; control < controls; ++control) {
    NSString *name = shader.parameters[control].name;
    for (NSUInteger word = 0; word < words; ++word)
      for (NSUInteger opened = 0; opened < 2; ++opened) {
        double since = [scene sinceSaidOfWord:word before:opened ? exposure : 0];
        factors[((opened ? controls : 0) + control) * words + word] =
            (float)(own ? [motion wordsFactorForValue:name at:since] : [motion inFactorForValue:name at:since]);
      }
  }
  return TextFactorTexture(device, factors, words, controls * 2);
}
