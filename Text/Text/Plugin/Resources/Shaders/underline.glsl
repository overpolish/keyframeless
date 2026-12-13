// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Underline"
// A line under the word being said, as wide as the word, sliding to each word
// as it is said along a line and crossing over, fading out and in, to a word
// on another line, in its Slide Time.

// #color label="Color" default="#ffd60a"
uniform vec4 uColor;
// #float label="Thickness" min=0 max=0.3 default=0.08
uniform float uThickness;
// #float label="Below" min=0 max=0.5 default=0.17
uniform float uBelow;
// #float label="Slide Time" min=0 max=1 default=0.3
uniform float uSlideTime;

vec4 lineUnder(vec4 word, float baseline, float em) {
  float thickness = uThickness * em;
  return vec4(word.x, baseline - uBelow * em - 0.5 * thickness, word.z, thickness);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  if (!iHasSaid || uThickness <= 0.0) return;
  vec4 from = lineUnder(iSaidFrom, iSaidLine.x, iSaidLine.y), to = lineUnder(iSaidTo, iSaidLine.z, iSaidLine.w);
  vec2 rest = saidRest(fragCoord);
  float cover = 0.0;
  int steps = saidSteps(uSlideTime);
  for (int i = 0; i < steps; ++i) {
    vec4 line = mix(from, to, saidSlideAt(i, steps, uSlideTime));
    float leaving = edge(boxDistance(rest, line, 0.5 * line.w)), arrived = edge(boxDistance(rest, to, 0.5 * to.w));
    cover += mix(leaving, arrived, saidCrossAt(i, steps, uSlideTime));
  }
  cover *= iSaidOpacity / float(steps);
  fragColor = over(premultiplied(uColor) * cover, fragColor);
}
