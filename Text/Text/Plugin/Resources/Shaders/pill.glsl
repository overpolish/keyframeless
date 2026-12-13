// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Pill"
// A box over the word being said, sliding to each word as it is said along a
// line and crossing over, fading out and in, to a word on another line, in
// its Slide Time. The type
// it covers takes black or white, whichever reads on it, unless the look gives
// the said word a colour, so only what the box covers turns as it slides; it
// goes in front of the face. Inside the box the type is drawn in that colour
// at its own opacity in place of what is below, so a word fading in under the
// box fades in turned, never showing its own colour first.

// #color label="Color" default="#ffd60a"
uniform vec4 uColor;
// #float label="Padding" min=0 max=1 default=0.12
uniform float uPadding;
// #float label="Corners" min=0 max=1 default=0.25
uniform float uRadius;
// #float label="Slide Time" min=0 max=1 default=0.3
uniform float uSlideTime;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  if (!iHasSaid) return;
  vec2 rest = saidRest(fragCoord);
  float pad = uPadding * iEm, radius = uRadius * iEm, inside = 0.0;
  int steps = saidSteps(uSlideTime);
  for (int i = 0; i < steps; ++i) {
    vec4 box = grow(mix(iSaidFrom, iSaidTo, saidSlideAt(i, steps, uSlideTime)), pad);
    float leaving = edge(boxDistance(rest, box, radius)), arrived = edge(boxDistance(rest, grow(iSaidTo, pad), radius));
    inside += mix(leaving, arrived, saidCrossAt(i, steps, uSlideTime));
  }
  inside /= float(steps);
  vec4 pill = over(premultiplied(iSaidColor) * textMasks(fragCoord).r, premultiplied(uColor) * iSaidOpacity);
  fragColor = mix(fragColor, pill, inside);
}
