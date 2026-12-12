/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextShaderHost.h"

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
     "#define iSaidSlide ssLanes[10].x\n"
     "#define iSaidFade ssLanes[10].y\n"
     "#define iSaidOpacity ssLanes[10].z\n"
     "#define iLine(i) ssLanes[18 + (i)]\n"
     "#define iWordCount int(ssLanes[10].w)\n"
     "#define iInEnd ssLanes[34].x\n"
     "#define iOutStart ssLanes[34].y\n"
     "const float ssFar = 1.0e4;\n"
     "vec4 over(vec4 top, vec4 under) { return top + under * (1.0 - top.a); }\n"
     "vec4 premultiplied(vec4 c) { return vec4(c.rgb * c.a, c.a); }\n"
     "vec4 below(vec2 p) { return texture(iChannel0, (p - ssLanes[16].zw) / ssLanes[16].xy / ssLanes[17].xy); }\n"
     "vec2 ssInputUV(vec2 p) { return (p - ssLanes[15].xy) / ssLanes[15].zw; }\n"
     "bool ssInInput(vec2 uv) { return all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0))); }\n"
     "vec4 textMasks(vec2 p) {\n"
     "  vec2 uv = ssInputUV(p);\n"
     "  return ssInInput(uv) ? texture(iTextShape, uv) * texture(iTextOpacity, uv) : vec4(0.0);\n"
     "}\n"
     "vec4 ssField(sampler2D field, vec2 p) {\n"
     "  vec2 uv = ssInputUV(p);\n"
     "  if (!ssInInput(uv)) return vec4(ssFar, 0.0, ssFar, 0.0);\n"
     "  vec4 f = texture(field, uv);\n"
     "  return vec4(f.x * iPixel, f.y, f.z * iPixel, f.w);\n"
     "}\n"
     "int textWord(vec2 p) {\n"
     "  vec2 uv = ssInputUV(p);\n"
     "  if (!ssInInput(uv)) return -1;\n"
     "  ivec2 texel = ivec2(clamp(uv * ssLanes[17].zw, vec2(0.0), ssLanes[17].zw - 1.0));\n"
     "  return int(texelFetch(iTextWords, texel, 0).r * 255.0 + 0.5) - 1;\n"
     "}\n"
     "float random(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }\n"
     "float noise(vec2 p) {\n"
     "  vec2 i = floor(p), f = fract(p), u = f * f * (3.0 - 2.0 * f);\n"
     "  return mix(mix(random(i), random(i + vec2(1.0, 0.0)), u.x), mix(random(i + vec2(0.0, 1.0)), random(i + 1.0), u.x), u.y);\n"
     "}\n"
     "float textDistance(vec2 p) { return ssField(iTextDistance, p).x; }\n"
     "float textNearOpacity(vec2 p) { return ssField(iTextDistance, p).y; }\n"
     "float accentDistance(vec2 p) { return ssField(iTextDistance, p).z; }\n"
     "float saidDistance(vec2 p) { return ssField(iSaidDistance, p).x; }\n"
     "float saidNearOpacity(vec2 p) { return ssField(iSaidDistance, p).y; }\n"
     "float previousDistance(vec2 p) { return ssField(iSaidDistance, p).z; }\n"
     "float previousNearOpacity(vec2 p) { return ssField(iSaidDistance, p).w; }\n"
     "float edge(float d) { return clamp(0.5 - d / iPixel, 0.0, 1.0); }\n"
     "ivec2 ssStrokeNear(vec2 p) {\n"
     "  vec2 uv = ssInputUV(p);\n"
     "  if (!ssInInput(uv)) return ivec2(-1);\n"
     "  ivec2 texel = ivec2(clamp(uv * ssLanes[17].zw, vec2(0.0), ssLanes[17].zw - 1.0));\n"
     "  vec4 f = texelFetch(iTextStroke, texel, 0);\n"
     "  return ivec2(int(f.y * 65535.0 + 0.5), int(f.w * 65535.0 + 0.5)) - 1;\n"
     "}\n"
     "vec4 ssStrokeSegment(int i, out vec4 along) {\n"
     "  ivec2 at = ivec2((i % 1024) * 2, i / 1024);\n"
     "  along = texelFetch(iTextStrokeSegments, at + ivec2(1, 0), 0);\n"
     "  return texelFetch(iTextStrokeSegments, at, 0);\n"
     "}\n"
     "float ssSegmentDistance(vec2 p, vec2 a, vec2 ab, out float t) {\n"
     "  t = dot(ab, ab) > 0.0 ? clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0) : 0.0;\n"
     "  return length(p - a - ab * t);\n"
     "}\n"
     "// Measures segment i for the nearest stroke, `nearest`, its distance and\n"
     "// thickness, and for the nearest written up to `upTo`, `best`.\n"
     "void ssStrokeMeasure(int i, vec2 p, float upTo, inout vec4 best, inout vec2 nearest, inout bool beyond) {\n"
     "  vec4 along;\n"
     "  vec4 s = ssStrokeSegment(i, along);\n"
     "  vec2 a = s.xy, ab = s.zw - s.xy;\n"
     "  float t;\n"
     "  float whole = ssSegmentDistance(p, a, ab, t);\n"
     "  if (whole < nearest.x) nearest = vec2(whole, mix(along.z, along.w, t));\n"
     "  if (along.x > upTo) {\n"
     "    beyond = true;\n"
     "    return;\n"
     "  }\n"
     "  float part = along.x + along.y > upTo && along.y > 0.0 ? (upTo - along.x) / along.y : 1.0;\n"
     "  float d = part < 1.0 ? ssSegmentDistance(p, a, ab * part, t) : whole;\n"
     "  if (d < best.x) best = vec4(d, along.x + along.y * part * t, atan(ab.y, ab.x), mix(along.z, along.w, part * t));\n"
     "}\n"
     "// The segment the pen is on at `upTo`: starts rise through the table.\n"
     "int ssStrokeAt(float upTo, int count) {\n"
     "  int low = 0, high = count - 1;\n"
     "  for (int step = 0; step < 17 && low < high; ++step) {\n"
     "    int middle = (low + high + 1) / 2;\n"
     "    vec4 along;\n"
     "    ssStrokeSegment(middle, along);\n"
     "    if (along.x <= upTo) low = middle; else high = middle - 1;\n"
     "  }\n"
     "  return low;\n"
     "}\n"
     "// The nearest point of the strokes written up to `upTo` of their length:\n"
     "// x its distance, y how far along the strokes it lies, z the direction\n"
     "// of its segment, w half the letter's thickness there; and in `nearest`\n"
     "// the distance and thickness of the nearest stroke, written or not. The\n"
     "// field gives the nearest segment, to within a pixel or so, and where\n"
     "// strokes cross one of each; the segments either side are measured too.\n"
     "// Within a stroke's thickness of the strokes, where those segments are\n"
     "// not written yet, the pen's own segment is measured as well, ending the\n"
     "// stroke in a round tip, and so are those found a little way around,\n"
     "// which may be written strokes running beside unwritten ones.\n"
     "vec4 ssStrokeNearest(vec2 p, float upTo, out vec2 nearest) {\n"
     "  ivec2 near = ssStrokeNear(p);\n"
     "  vec4 best = vec4(ssFar, 0.0, 0.0, 0.0);\n"
     "  nearest = vec2(ssFar, 0.0);\n"
     "  ivec2 size = textureSize(iTextStrokeSegments, 0);\n"
     "  int count = size.x / 2 * size.y;\n"
     "  bool beyond = false;\n"
     "  for (int n = 0; n < 2; ++n) {\n"
     "    int k = n == 0 ? near.x : near.y;\n"
     "    if (k < 0 || (n == 1 && k == near.x)) continue;\n"
     "    for (int i = max(k - 2, 0); i <= min(k + 2, count - 1); ++i) ssStrokeMeasure(i, p, upTo, best, nearest, beyond);\n"
     "  }\n"
     "  if (beyond && best.x > nearest.x + iPixel && nearest.x <= 1.5 * nearest.y + iPixel) {\n"
     "    int pen = ssStrokeAt(upTo, count);\n"
     "    for (int i = max(pen - 2, 0); i <= pen; ++i) ssStrokeMeasure(i, p, upTo, best, nearest, beyond);\n"
     "    for (int around = 0; around < 8; ++around) {\n"
     "      float angle = float(around) * 0.785398;\n"
     "      ivec2 more = ssStrokeNear(p + 0.06 * iEm * vec2(cos(angle), sin(angle)));\n"
     "      for (int n = 0; n < 2; ++n) {\n"
     "        int k = n == 0 ? more.x : more.y;\n"
     "        if (k < 0 || (n == 1 && k == more.x)) continue;\n"
     "        for (int i = max(k - 1, 0); i <= min(k + 1, count - 1); ++i) ssStrokeMeasure(i, p, upTo, best, nearest, beyond);\n"
     "      }\n"
     "    }\n"
     "  }\n"
     "  return best;\n"
     "}\n"
     "vec4 ssStrokeAll(vec2 p) {\n"
     "  vec2 nearest;\n"
     "  return ssStrokeNearest(p, 2.0, nearest);\n"
     "}\n"
     "float strokeDistance(vec2 p) { return ssStrokeAll(p).x; }\n"
     "float strokeWrittenDistance(vec2 p, float upTo) {\n"
     "  vec2 nearest;\n"
     "  return ssStrokeNearest(p, upTo, nearest).x;\n"
     "}\n"
     "float strokeProgress(vec2 p) { return ssStrokeAll(p).y; }\n"
     "float strokeDirection(vec2 p) { return mod(ssStrokeAll(p).z, 3.14159265); }\n"
     "float strokeRadius(vec2 p) { return ssStrokeAll(p).w; }\n"
     "// How much of p the pen has written by `upTo`: the letter within its own\n"
     "// thickness of the written strokes, a round tip at the pen, and whatever\n"
     "// lies nearest a written stroke, so serifs, ends and what the layers\n"
     "// draw around the letter follow them.\n"
     "float strokeWritten(vec2 p, float upTo) {\n"
     "  if (upTo >= 1.0) return 1.0;\n"
     "  if (upTo <= 0.0) return 0.0;\n"
     "  vec2 nearest;\n"
     "  vec4 written = ssStrokeNearest(p, upTo, nearest);\n"
     "  if (written.x >= ssFar) return 0.0;\n"
     "  return max(edge(written.x - written.w), edge(written.x - nearest.x - iPixel));\n"
     "}\n"
     "vec2 ssMove(vec4 m, vec4 t, vec2 p) { return vec2(m.x * p.x + m.z * p.y + t.x, m.y * p.x + m.w * p.y + t.y); }\n"
     "vec2 wholeRest(vec2 p) { return ssMove(ssLanes[11], ssLanes[12], p); }\n"
     "vec2 saidRest(vec2 p) { return ssMove(ssLanes[13], ssLanes[14], p); }\n"
     "vec4 grow(vec4 box, float by) { return vec4(box.xy - by, box.zw + 2.0 * by); }\n"
     "float boxDistance(vec2 p, vec4 box, float radius) {\n"
     "  radius = min(radius, 0.5 * min(box.z, box.w));\n"
     "  vec2 q = abs(p - box.xy - 0.5 * box.zw) - 0.5 * box.zw + radius;\n"
     "  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;\n"
     "}\n";

@implementation TextShaderHost

+ (SSHost *)host {
  static SSHost *host;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    host = [[SSHost alloc] initWithUniformCount:TextHostLaneCount
                                   declarations:TextPrelude
                                       textures:@[
                                         @"iChannel0", @"iTextShape", @"iTextOpacity", @"iTextWords", @"iTextDistance", @"iSaidDistance",
                                         @"iTextStroke", @"iTextStrokeSegments"
                                       ]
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
  lanes[10] = (simd_float4){(float)geometry.slide, (float)geometry.fade, (float)geometry.opacity,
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
  NSUInteger words = scene.layout.words.count;
  BOOL moving = timing.duration > 0;
  double inEnd = moving && timing.play.in ? [look.motion.in durationForWords:words] : -TextHostFarSeconds;
  double outStart = moving && timing.play.out ? timing.duration - [look.motion.out durationForWords:words] : TextHostFarSeconds;
  lanes[34] = (simd_float4){(float)inEnd, (float)outStart, 0, 0};
}
