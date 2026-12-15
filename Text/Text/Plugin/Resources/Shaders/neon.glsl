// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Neon" symbol="lightbulb"
// The type as a glowing tube: a near-white core in the tube's colour with
// light spreading around it, each word flickering now and then on its own.

// #color label="Tube" default="#ff3df5"
uniform vec4 uTube;
// #float label="Glow" min=0 max=1 default=0.45
uniform float uGlow;
// #float label="Flicker" min=0 max=1 default=0.5
uniform float uFlicker;

// How lit a word is: now and then it dips for a moment.
float lit(int word) {
  float tick = floor(iTime * 15.0);
  float dip = step(1.0 - 0.08 * uFlicker, random(vec2(tick, float(word) + 0.5)));
  return 1.0 - 0.75 * dip;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  float cover = textMasks(fragCoord).r;
  int word = textWord(fragCoord);
  float light = lit(word < 0 ? 0 : word);
  vec3 core = mix(uTube.rgb, vec3(1.0), 0.65);
  float radius = max(uGlow * iEm, 1.0);
  float glow = exp(-max(textDistance(fragCoord), 0.0) / (0.35 * radius)) * textNearOpacity(fragCoord) * 0.85;
  vec4 tube = vec4(core * cover, cover) * light;
  vec4 halo = vec4(uTube.rgb * glow, glow) * uTube.a * light;
  fragColor = over(tube, over(halo, below(fragCoord)));
}
