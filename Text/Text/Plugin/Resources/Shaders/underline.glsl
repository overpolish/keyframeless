// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Underline"
// A line under the word being said, as wide as the word, sliding to each word
// as it is said.

// #color label="Color" default="#ffd60a"
uniform vec4 uColor;
// #float label="Thickness" min=0 max=0.3 default=0.08
uniform float uThickness;
// #float label="Below" min=0 max=0.5 default=0.17
uniform float uBelow;

vec4 lineUnder(vec4 word, float baseline, float em) {
  float thickness = uThickness * em;
  return vec4(word.x, baseline - uBelow * em - 0.5 * thickness, word.z, thickness);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  if (!iHasSaid || uThickness <= 0.0) return;
  vec4 from = lineUnder(iSaidFrom, iSaidLine.x, iSaidLine.y), to = lineUnder(iSaidTo, iSaidLine.z, iSaidLine.w);
  vec4 line = mix(from, to, iSaidSlide);
  float cover = edge(boxDistance(saidRest(fragCoord), line, 0.5 * line.w)) * iSaidOpacity;
  fragColor = over(premultiplied(uColor) * cover, fragColor);
}
