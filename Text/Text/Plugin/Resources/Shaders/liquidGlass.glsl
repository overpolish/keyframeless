// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Liquid Glass" symbol="drop"
// Clear glass in the shape of the type over the footage. Each letter is a
// lens with a rounded rim: across its middle the footage shows through clear,
// and in a narrow band at the rim it is pulled in from further inside, split
// faintly into colour and softened, the way liquid glass bends what lies
// behind it. A hairline of light runs just inside the edge, white on the side
// facing Light Angle and cool blue on the far side, with soft shading inside
// the rim and a warm caustic on the edges facing away. It draws the type
// itself, in place of the face.
//
// The lens follows the glass controls of bilalgursen/liquid-glass
// (https://github.com/bilalgursen/liquid-glass), Copyright (c) 2026 Bilal
// Abdullah Gürşen, under the MIT licence (THIRD-PARTY-NOTICES.md): the rim's
// profile, the band the refraction and frost follow, the dispersion, the rim
// light and the inner shading, worked from a letter's signed distance in place
// of a rounded box's, and darkening linear colour where it darkened sRGB.

// #float label="Bevel" min=0.02 max=0.4 default=0.1
uniform float uBevel;
// #float label="Refraction" min=0 max=1 default=0.6
uniform float uRefraction;
// #float label="Dispersion" min=0 max=1 default=0.5
uniform float uDispersion;
// #float label="Edge Frost" min=0 max=0.1 default=0.012
uniform float uFrost;
// #float label="Rim" min=0 max=2 default=1
uniform float uRim;
// #float label="Shading" min=0 max=1 default=0.6
uniform float uShading;
// #float label="Tint" min=0 max=1 default=0
uniform float uTint;
// #float label="Light Angle" min=0 max=360 default=135
uniform float uLightAngle;

// How high the glass stands `d` from the edge, 0 at the edge rising along a
// rounded shoulder to 1 a bevel's width in.
float rimHeight(float d, float bevel) {
  float shoulder = 1.0 - pow(clamp(-d / bevel, 0.0, 1.0), 0.7142857);
  return sqrt(max(1.0 - shoulder * shoulder, 0.0));
}

// The footage at q, frosted over `radius` by a few taps around it.
vec4 through(vec2 q, float radius) {
  if (radius < iPixel) return backdrop(q);
  vec4 sum = vec4(0.0);
  float turn = random(q) * 6.2831853;
  for (int i = 0; i < 6; ++i) {
    float a = turn + 6.2831853 * float(i) / 6.0;
    sum += backdrop(q + vec2(cos(a), sin(a)) * radius);
  }
  return sum / 6.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  float cover = textMasks(fragCoord).r;
  if (cover <= 0.0) return;
  float bevel = max(uBevel * iEm, 2.0 * iPixel), d = textDistance(fragCoord), nudge = max(2.5 * iPixel, 0.015 * iEm);
  // The slope is taken across a few pixels, and across more on big type,
  // whose distances are measured coarser, so the distance's steps along a
  // curve do not show in which way the edge faces.
  vec2 slope = vec2(textDistance(fragCoord + vec2(nudge, 0.0)) - textDistance(fragCoord - vec2(nudge, 0.0)),
                    textDistance(fragCoord + vec2(0.0, nudge)) - textDistance(fragCoord - vec2(0.0, nudge)));
  vec2 outward = dot(slope, slope) > 0.0 ? normalize(slope) : vec2(0.0);
  float depth = 1.0 - rimHeight(d, bevel);
  // A letter's stroke is mostly rim, so the band the glass bends in runs
  // further in than on a broad pane.
  float band = smoothstep(0.6 * bevel, 0.0, -d);

  // The footage pulled in from further inside across the rim's band, each
  // colour a little more or less, and softened towards the edge.
  vec2 pull = -outward * uRefraction * 0.3 * iEm * pow(band, 1.6);
  float spread = 0.35 * uDispersion, frost = uFrost * iEm * pow(band, 1.3);
  vec4 green = through(fragCoord + pull, frost);
  vec3 glass = vec3(through(fragCoord + pull * (1.0 + spread), frost).r, green.g,
                    through(fragCoord + pull * (1.0 - spread), frost).b);
  // Where nothing lies under the title the glass shows the clip's Color.
  glass += (1.0 - green.a) * iTextColor.rgb * 0.85;
  glass = mix(glass, iTextColor.rgb, uTint * 0.6);

  float angle = radians(uLightAngle);
  vec2 light = vec2(cos(angle), sin(angle));
  float facing = clamp(dot(outward, light), 0.0, 1.0), away = clamp(-dot(outward, light), 0.0, 1.0);

  // Shading inside the rim, darkest on the side away from the light.
  float inner = smoothstep(-0.19 * bevel, -0.024 * bevel, d) * (away + 0.15 * facing) * uShading * 1.1;
  inner += smoothstep(-0.73 * bevel, -0.13 * bevel, d) * away * uShading * 0.5;
  inner += exp(-pow(abs((d + 0.45 * bevel) / (0.26 * bevel)), 2.0)) * (0.9 * away + 0.3) * uShading * 0.4;
  glass *= clamp(1.0 - inner, 0.0, 1.0);

  // A hairline of light just inside the edge, white towards the light and
  // cool on the far side, and a warm caustic on the edges facing away.
  float hairline = max(1.1 * iPixel, 1.0);
  float rim = smoothstep(1.6 * hairline, 0.0, abs(d + 1.8 * hairline)) * (pow(facing, 2.0) * 0.9 + pow(away, 2.0) * 0.55);
  vec3 rimColour = mix(vec3(1.0), vec3(0.12, 0.6, 1.2), away * 0.85);
  glass += rimColour * rim * uRim;
  glass += vec3(1.0, 0.92, 0.86) * smoothstep(0.72, 0.98, depth) * away * 0.35 * uRim;

  fragColor = mix(fragColor, vec4(clamp(glass, 0.0, 1.0), 1.0), cover);
}
