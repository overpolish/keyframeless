/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextShaderHost.h"

#import "TextShaderStrokes.h"

// The names TextShaderHost.h lists, read from the lanes TextFillHostLanes
// fills. Shapes are measured up to TextInputReach ems; past that a distance
// reads far.
static NSString *const TextPrelude =
    @"#define iResolution vec3(ssLanes[0].xy, 1.0)\n"
     "#define iTime ssLanes[0].z\n"
     "#define iDuration ssLanes[0].w\n"
     "#define iEm ssLanes[1].x\n"
     "#define iOutline ssLanes[1].y\n"
     "#define iPixel ssLanes[1].z\n"
     "#define iOpacity ssLanes[1].w\n"
     "#define iBox ssLanes[2]\n"
     "#define iTextColor ssLanes[3]\n"
     "#define iAccentColor ssLanes[4]\n"
     "#define iSaidColor ssLanes[5]\n"
     "#define iAccentApart (ssLanes[6].x > 0.5)\n"
     "#define iSaidApart (ssLanes[6].y > 0.5)\n"
     "#define iHasSaid (ssLanes[6].z > 0.5)\n"
     "#define iLineCount int(ssLanes[6].w)\n"
     "#define iSaidFrom ssLanes[7]\n"
     "#define iSaidTo ssLanes[8]\n"
     "#define iSaidLine ssLanes[9]\n"
     "#define iSaidSince ssLanes[10].x\n"
     "#define iExposure ssLanes[34].z\n"
     "#define iHasBackdrop (ssLanes[34].w > 0.5)\n"
     "#define iSaidOpacity ssLanes[10].z\n"
     "#define iLine(i) ssLanes[18 + (i)]\n"
     "#define iWordCount int(ssLanes[10].w)\n"
     "#define iInEnd ssLanes[34].x\n"
     "#define iOutStart ssLanes[34].y\n"
     "const float ssFar = 1.0e4;\n"
     "vec4 over(vec4 top, vec4 under) { return top + under * (1.0 - top.a); }\n"
     "vec4 premultiplied(vec4 c) { return vec4(c.rgb * c.a, c.a); }\n"
     "vec4 below(vec2 p) { return texture(iChannel0, (p - ssLanes[16].zw) / ssLanes[16].xy / ssLanes[17].xy); }\n"
     "vec2 ssMove(vec4 m, vec4 t, vec2 p) { return vec2(m.x * p.x + m.z * p.y + t.x, m.y * p.x + m.w * p.y + t.y); }\n"
     // The inputs may be drawn at rest and read through the whole text's pose:
     // lanes 37 and 38 move a point into them, and lane 39 scales what they
     // measure back to the frame, gives the opacity they leave out and how
     // many glyph pixels a distance field's pixel spans. The fields cover
     // lane 40, the glyphs lane 15.
     "vec2 ssInputUV(vec2 p) { return (ssMove(ssLanes[37], ssLanes[38], p) - ssLanes[15].xy) / ssLanes[15].zw; }\n"
     "vec2 ssFieldUV(vec2 p) { return (ssMove(ssLanes[37], ssLanes[38], p) - ssLanes[40].xy) / ssLanes[40].zw; }\n"
     "float ssFieldScale() { return iPixel * ssLanes[39].x * ssLanes[39].z; }\n"
     "bool ssInInput(vec2 uv) { return all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0))); }\n"
     "vec4 textMasks(vec2 p) {\n"
     "  vec2 uv = ssInputUV(p);\n"
     "  return ssInInput(uv) ? texture(iTextShape, uv) * texture(iTextOpacity, uv) * ssLanes[39].y : vec4(0.0);\n"
     "}\n"
     "vec4 ssField(sampler2D field, vec2 p) {\n"
     "  vec2 uv = ssFieldUV(p);\n"
     "  if (!ssInInput(uv)) return vec4(ssFar, 0.0, ssFar, 0.0);\n"
     "  vec4 f = texture(field, uv);\n"
     "  return vec4(f.x * ssFieldScale(), f.y * ssLanes[39].y, f.z * ssFieldScale(), f.w * ssLanes[39].y);\n"
     "}\n"
     "int textWord(vec2 p) {\n"
     "  vec2 uv = ssInputUV(p);\n"
     "  if (!ssInInput(uv)) return -1;\n"
     "  ivec2 texel = ivec2(clamp(uv * ssLanes[17].zw, vec2(0.0), ssLanes[17].zw - 1.0));\n"
     "  return int(texelFetch(iTextWords, texel, 0).r * 255.0 + 0.5) - 1;\n"
     "}\n"
     // A control's factor at a word, from TextLayerWordFactors: 1 at no word.
     "float ssWordFactor(int control, int word) {\n"
     "  ivec2 size = textureSize(iWordFactors, 0);\n"
     "  return word < 0 || word >= size.x || control >= size.y ? 1.0 : texelFetch(iWordFactors, ivec2(word, control), 0).r;\n"
     "}\n"
     "vec4 ssWordColour(vec4 c, float f) { return vec4(c.rgb, c.a * f); }\n"
     "vec3 ssWordColour(vec3 c, float f) { return c; }\n"
     "#define wordValue(name, word) name##_word(word)\n"
     // Claims for the smear (TextChain.h): word + 1 in an 8-bit target, at
     // full strength or not at all, so a claim never blends into another.
     "void claimWord(int word, float coverage) {\n"
     "  if (word >= 0 && word < 255 && coverage > 0.0) ssClaim = vec4(float(word + 1) / 255.0, 0.0, 0.0, 1.0);\n"
     "}\n"
     "float random(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }\n"
     "float noise(vec2 p) {\n"
     "  vec2 i = floor(p), f = fract(p), u = f * f * (3.0 - 2.0 * f);\n"
     "  return mix(mix(random(i), random(i + vec2(1.0, 0.0)), u.x), mix(random(i + vec2(0.0, 1.0)), random(i + 1.0), u.x), u.y);\n"
     "}\n"
     "vec4 backdrop(vec2 p) { return texture(iBackdrop, (p - ssLanes[36].xy) / ssLanes[36].zw); }\n"
     "float ssInside(vec2 p) { vec2 uv = ssFieldUV(p); return ssInInput(uv) ? texture(iTextInside, uv).x * ssFieldScale() : 0.0; }\n"
     "float textDistance(vec2 p) { return ssField(iTextDistance, p).x - ssInside(p); }\n"
     "float textNearOpacity(vec2 p) { return ssField(iTextDistance, p).y; }\n"
     "float accentDistance(vec2 p) { return ssField(iTextDistance, p).z; }\n"
     "float saidDistance(vec2 p) { return ssField(iSaidDistance, p).x; }\n"
     "float saidNearOpacity(vec2 p) { return ssField(iSaidDistance, p).y; }\n"
     "float previousDistance(vec2 p) { return ssField(iSaidDistance, p).z; }\n"
     "float previousNearOpacity(vec2 p) { return ssField(iSaidDistance, p).w; }\n"
     "float edge(float d) { return clamp(0.5 - d / iPixel, 0.0, 1.0); }\n"
     "vec2 wholeRest(vec2 p) { return ssMove(ssLanes[11], ssLanes[12], p); }\n"
     "vec2 saidRest(vec2 p) { return ssMove(ssLanes[13], ssLanes[14], p); }\n"
     "vec4 grow(vec4 box, float by) { return vec4(box.xy - by, box.zw + 2.0 * by); }\n"
     "float boxDistance(vec2 p, vec4 box, float radius) {\n"
     "  radius = min(radius, 0.5 * min(box.z, box.w));\n"
     "  vec2 q = abs(p - box.xy - 0.5 * box.zw) - 0.5 * box.zw + radius;\n"
     "  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;\n"
     "}\n"
     // A mark's path: 0 arrived, 1 sliding along a line, 2 crossing lines.
     "float ssSaidShare(float since, float duration) { return duration > 0.0 ? clamp(since / duration, 0.0, 1.0) : step(0.0, since); }\n"
     "float ssSaidSlideSince(float since, float duration) {\n"
     "  if (ssLanes[10].y != 1.0) return ssLanes[10].y == 0.0 ? 1.0 : 0.0;\n"
     "  float t = ssSaidShare(since, duration);\n"
     "  return 1.0 - (1.0 - t) * (1.0 - t) * (1.0 - t);\n"
     "}\n"
     "float ssSaidCrossSince(float since, float duration) {\n"
     "  float t = ssSaidShare(since, duration);\n"
     "  return ssLanes[10].y == 2.0 ? t * t * (3.0 - 2.0 * t) : 0.0;\n"
     "}\n"
     "float saidSlide(float duration) { return ssSaidSlideSince(iSaidSince, duration); }\n"
     "float saidCross(float duration) { return ssSaidCrossSince(iSaidSince, duration); }\n"
     "float saidFade(float duration) { return ssLanes[10].y == 0.0 ? 1.0 : ssSaidShare(iSaidSince, duration); }\n"
     // As many steps as keep a sliding mark's edge under a pixel from one to
     // the next, as TextMotionBlur.h counts samples for moving words.
     "int saidSteps(float duration) {\n"
     "  vec4 opened = mix(iSaidFrom, iSaidTo, ssSaidSlideSince(ssLanes[35].x, duration));\n"
     "  vec4 closed = mix(iSaidFrom, iSaidTo, saidSlide(duration));\n"
     "  float travel = max(length(closed.xy - opened.xy), length(closed.xy + closed.zw - opened.xy - opened.zw)) / iPixel;\n"
     "  return travel < 1.5 ? 1 : int(clamp(ceil(travel / 0.75) + 1.0, 8.0, 48.0));\n"
     "}\n"
     "float ssSaidStep(int i, int steps) { return steps > 1 ? (float(i) + 0.5) / float(steps) : 1.0; }\n"
     "float ssSaidSinceAt(int i, int steps) { return mix(ssLanes[35].x, iSaidSince, ssSaidStep(i, steps)); }\n"
     "float saidSlideAt(int i, int steps, float duration) { return ssSaidSlideSince(ssSaidSinceAt(i, steps), duration); }\n"
     "float saidCrossAt(int i, int steps, float duration) { return ssSaidCrossSince(ssSaidSinceAt(i, steps), duration); }\n"
     "int exposureSteps(float travel) {\n"
     "  travel /= iPixel;\n"
     "  return iExposure <= 0.0 || travel < 1.5 ? 1 : int(clamp(ceil(travel / 0.75) + 1.0, 8.0, 48.0));\n"
     "}\n"
     "float exposureTimeAt(int i, int steps) { return iTime - iExposure * (1.0 - ssSaidStep(i, steps)); }\n"
     // The mean of clamp(x, 0, 1) as x runs evenly from `from` to `to`.
     "float rampAverage(float from, float to) {\n"
     "  if (abs(to - from) < 1e-6) return clamp(to, 0.0, 1.0);\n"
     "  vec2 x = vec2(from, to), area = mix(0.5 * x * x, x - 0.5, step(1.0, x)) * step(0.0, x);\n"
     "  return (area.y - area.x) / (to - from);\n"
     "}\n";

// Each control's value at a word, which wordValue names: its lane's value with
// that word's factor in place of the lanes' own, a point's offset from the
// text box's centre scaled as TextLayerLanes scales it.
static NSDictionary<NSNumber *, NSString *> *TextWordForms(void) {
  return @{
    @(SSParameterFloat) : @"#define $name_word(w) ($name * ssWordFactor($index, w))",
    @(SSParameterInt) : @"#define $name_word(w) ($name)",
    @(SSParameterBool) : @"#define $name_word(w) ($name)",
    @(SSParameterColor) : @"#define $name_word(w) ssWordColour($name, ssWordFactor($index, w))",
    @(SSParameterPoint) : @"#define $name_word(w) (iBox.xy + 0.5 * iBox.zw + ($name - iBox.xy - 0.5 * iBox.zw) * ssWordFactor($index, w))"
  };
}

@implementation TextShaderHost

+ (SSHost *)host {
  static SSHost *host;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    host = [[SSHost alloc] initWithUniformCount:TextHostLaneCount
                                   declarations:[TextPrelude stringByAppendingString:TextStrokePrelude]
                            controlDeclarations:TextWordForms()
                                       textures:@[
                                         @"iChannel0", @"iTextShape", @"iTextOpacity", @"iTextWords", @"iTextDistance", @"iSaidDistance",
                                         @"iTextStroke", @"iTextStrokeSegments", @"iTextStrokeOwner", @"iBackdrop",
                                         @"iTextInside", @"iWordFactors"
                                       ]
                                        outputs:@[ @"ssClaim" ]
                                      fragCoord:@"(gl_FragCoord.xy * ssLanes[16].xy + ssLanes[16].zw)"];
  });
  return host;
}

@end

static simd_float4 TextRectLane(CGRect rect) {
  return (simd_float4){(float)rect.origin.x, (float)rect.origin.y, (float)rect.size.width, (float)rect.size.height};
}

static float TextLinear(float encoded) {
  return encoded <= 0.04045f ? encoded / 12.92f : powf((encoded + 0.055f) / 1.055f, 2.4f);
}

simd_float4 TextLinearColour(simd_float4 colour) {
  return (simd_float4){TextLinear(colour.x), TextLinear(colour.y), TextLinear(colour.z), colour.w};
}

static simd_float4 TextColourLane(TextColour colour) {
  return TextLinearColour((simd_float4){(float)colour.red, (float)colour.green, (float)colour.blue, (float)colour.alpha});
}

// A transform's inverse as two lanes: the matrix, then the translation.
static void TextInverseLanes(CGAffineTransform transform, simd_float4 *matrix, simd_float4 *translation) {
  CGAffineTransform inverse = CGAffineTransformInvert(transform);
  *matrix = (simd_float4){(float)inverse.a, (float)inverse.b, (float)inverse.c, (float)inverse.d};
  *translation = (simd_float4){(float)inverse.tx, (float)inverse.ty, 0, 0};
}

// Type that reads on `colour`: black on a light one, white on a dark one, as
// Screenwide sets a word on its pill.
static TextColour TextInkOn(simd_float4 colour) {
  BOOL light = 0.2126 * colour.x + 0.7152 * colour.y + 0.0722 * colour.z > 0.5;
  return light ? (TextColour){0, 0, 0, 1} : (TextColour){1, 1, 1, 1};
}

// The said word's colour: the look's, or failing that type that reads on the
// frontmost pill. A pill inks the type it covers itself, so the face colours
// the said word apart (the result) only when no pill does, or the whole word
// would turn while the pill is still sliding onto it.
static BOOL TextSaidColour(TextLook *look, TextColour *colour) {
  TextLayer *pill = nil;
  for (TextLayer *layer in look.layers.reverseObjectEnumerator)
    if ([layer.shader isEqualToString:@"pill"]) {
      pill = layer;
      break;
    }
  if (look.words.coloured) *colour = look.words.colour;
  else if (pill) *colour = TextInkOn([pill valueNamed:@"uColor" fallback:(simd_float4){1, 0.839f, 0.039f, 1}]);
  return look.words.coloured && !pill;
}

static const double TextHostFarSeconds = 1e6;

void TextFillHostLanes(simd_float4 *lanes, TextScene *scene, TextRenderPlacement placement) {
  memset(lanes, 0, TextHostLaneCount * sizeof(simd_float4));
  TextState *state = scene.state;
  TextLook *look = state.look;
  lanes[0] = (simd_float4){(float)placement.frame.width, (float)placement.frame.height, (float)state.timing.elapsed,
                           (float)state.timing.duration};
  lanes[1] = (simd_float4){(float)scene.em, (float)(look.outlineWidth * scene.em), (float)placement.pixel.width,
                           (float)scene.wholeOpacity};
  lanes[2] = TextRectLane(scene.layout.box);
  lanes[3] = TextColourLane(state.style.colour);
  TextAccent *accent = look.accent;
  lanes[4] = TextColourLane(accent.coloured ? accent.colour : state.style.colour);
  TextColour said = state.style.colour;
  BOOL saidApart = scene.said.word != NSNotFound && TextSaidColour(look, &said);
  lanes[5] = TextColourLane(said);
  NSArray<TextLine *> *lines = scene.layout.lines;
  NSUInteger lineCount = 0;
  for (TextLine *line in lines) {
    if (lineCount == TextHostLineLimit) break;
    lanes[18 + lineCount++] = TextRectLane(line.bounds.size.width > 0 ? line.bounds : CGRectZero);
  }
  TextSaidGeometry geometry = scene.saidGeometry;
  lanes[6] = (simd_float4){accent.coloured ? 1 : 0, saidApart ? 1 : 0, geometry.said ? 1 : 0, (float)lineCount};
  lanes[7] = TextRectLane(geometry.from);
  lanes[8] = TextRectLane(geometry.to);
  lanes[9] = (simd_float4){(float)geometry.fromBaseline, (float)geometry.fromEm, (float)geometry.toBaseline, (float)geometry.toEm};
  // A still's word was said infinitely long ago, which a shader's arithmetic
  // would turn into NaN; a million seconds is as settled.
  lanes[10] = (simd_float4){(float)MIN(geometry.since, TextHostFarSeconds), (float)geometry.path, (float)geometry.opacity,
                            (float)scene.layout.words.count};
  TextInverseLanes(scene.wholeTransform, &lanes[11], &lanes[12]);
  TextInverseLanes(geometry.transform, &lanes[13], &lanes[14]);
  lanes[15] = TextRectLane(placement.inputFrame);
  lanes[16] = (simd_float4){(float)placement.pixel.width, (float)placement.pixel.height, (float)placement.outputOrigin.x,
                            (float)placement.outputOrigin.y};
  lanes[17] = (simd_float4){(float)placement.outputPixels.width, (float)placement.outputPixels.height,
                            (float)placement.inputPixels.width, (float)placement.inputPixels.height};
  // A still, or a clip whose motion is switched off, puts the ends far away,
  // so what a layer draws once the text has arrived shows whole.
  TextTiming timing = state.timing;
  BOOL moving = timing.duration > 0;
  double inEnd = moving && timing.play.in ? look.inDuration : -TextHostFarSeconds;
  double outStart = moving && timing.play.out ? timing.duration - look.outDuration : TextHostFarSeconds;
  // The shutter opens no earlier than the clip starts.
  double exposure = MIN(timing.exposure, MAX(timing.elapsed, 0));
  BOOL backdrop = !CGRectIsNull(placement.backdropFrame) && CGRectGetWidth(placement.backdropFrame) > 0 &&
                  CGRectGetHeight(placement.backdropFrame) > 0;
  lanes[34] = (simd_float4){(float)inEnd, (float)outStart, (float)exposure, backdrop ? 1 : 0};
  // Without a picture under the title the lane still spans something, so a
  // shader's lookups divide by a size and read the empty stand-in.
  lanes[36] = backdrop ? TextRectLane(placement.backdropFrame) : (simd_float4){0, 0, 1, 1};
  lanes[35] = (simd_float4){(float)MIN(geometry.sinceOpened, TextHostFarSeconds), 0, 0, 0};
  CGAffineTransform input = scene.inputsToFrame;
  TextInverseLanes(input, &lanes[37], &lanes[38]);
  lanes[39] = (simd_float4){(float)hypot(input.a, input.b), (float)(scene.wholeOpacity / MAX(scene.inputOpacity, 1e-6)),
                            (float)MAX(placement.fieldFactor, 1), 0};
  lanes[40] = TextRectLane(placement.fieldFrame);
}
