// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Liquid Glass"
// Clear glass in the shape of the type over the footage: rounded at its
// edges, it bends what shows through it there, frosts it and splits it
// faintly into colour, takes a hint of the clip's Color, catches the light on
// the side facing Light Angle and shades the side away from it. It draws the
// type itself, in place of the face.

// #float label="Tint" min=0 max=1 default=0.06
uniform float uTint;
// #float label="Bevel" min=0.02 max=0.4 default=0.14
uniform float uBevel;
// #float label="Refraction" min=0 max=1 default=0.5
uniform float uRefraction;
// #float label="Frost" min=0 max=0.2 default=0.02
uniform float uFrost;
// #float label="Dispersion" min=0 max=1 default=0.25
uniform float uDispersion;
// #float label="Shine" min=0 max=2 default=1
uniform float uShine;
// #float label="Light Angle" min=0 max=360 default=120
uniform float uLightAngle;

const int ringTaps = 16;

// Which way the glass faces at p and how steeply, from the type around it:
// its coverage on three rings, weighted by direction and most on the outer
// ring, points into the letter near an edge and comes to nothing deep inside,
// which is the slope of a bevel `radius` wide. About 1 at the very edge.
vec2 outwardSlope(vec2 p, float radius) {
  vec2 inward = vec2(0.0);
  for (int i = 0; i < ringTaps; ++i) {
    float a = 6.2831853 * (float(i) + 0.5) / float(ringTaps);
    vec2 o = vec2(cos(a), sin(a));
    inward += o * (textMasks(p + o * radius).r * 0.5 + textMasks(p + o * 0.66 * radius).r * 0.33 +
                   textMasks(p + o * 0.33 * radius).r * 0.17);
  }
  return -inward * (6.0 / float(ringTaps));
}

// The footage seen through the glass: shifted by `shift`, each colour by a
// little more or less for dispersion, and frosted by taps around a circle.
vec4 seenThrough(vec2 p, vec2 shift, float spread, float frost) {
  vec4 seen = vec4(0.0);
  float turn = random(p) * 6.2831853;
  for (int i = 0; i < 6; ++i) {
    float a = turn + 6.2831853 * float(i) / 6.0;
    vec2 q = p + vec2(cos(a), sin(a)) * frost;
    vec4 green = backdrop(q + shift);
    seen += vec4(backdrop(q + shift * (1.0 + spread)).r, green.g, backdrop(q + shift * (1.0 - spread)).b, green.a);
  }
  return seen / 6.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  float cover = textMasks(fragCoord).r;
  if (cover <= 0.0) return;
  vec2 tilt = outwardSlope(fragCoord, max(uBevel * iEm, 2.0 * iPixel));
  float steep = min(length(tilt), 1.0);
  vec3 normal = normalize(vec3(tilt * 1.4, 1.0));
  vec2 shift = tilt * steep * uRefraction * 0.5 * iEm;
  vec4 seen = iHasBackdrop ? seenThrough(fragCoord, shift, 0.35 * uDispersion, uFrost * iEm) : vec4(0.0);

  float angle = radians(uLightAngle);
  vec2 light = vec2(cos(angle), sin(angle));
  vec3 toLight = normalize(vec3(light, 0.9)), halfway = normalize(toLight + vec3(0.0, 0.0, 1.0));
  float facing = steep > 1e-4 ? 0.5 + 0.5 * dot(tilt / length(tilt), light) : 0.5;
  float rim = smoothstep(0.55, 1.0, steep) * mix(0.05, 0.7, facing * facing);
  float specular = pow(max(dot(normal, halfway), 0.0), 90.0) * 0.8;
  float shade = smoothstep(0.5, 1.0, steep) * (1.0 - facing) * 0.3;
  float glint = clamp((rim + specular) * uShine, 0.0, 1.0);

  vec4 glass = over(premultiplied(vec4(iTextColor.rgb, uTint)), seen);
  glass.rgb *= 1.0 - shade;
  glass = over(vec4(vec3(glint), glint), glass);
  fragColor = mix(fragColor, glass, cover);
}
