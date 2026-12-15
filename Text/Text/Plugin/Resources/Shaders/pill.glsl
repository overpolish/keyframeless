// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Pill" symbol="capsule.fill"
// A box over the word being said, moving to each word as it is said: sliding
// along a line, and crossing over, fading out and in, to a word on another
// line. Arrive is how far it has come from the word before, which a Word by
// Word track moves from 0 to 1 as each word is said; Grow is its size about
// its middle, which in and out tracks can grow and shrink. It stays solid
// from word to word, fading only with the whole text. The type it covers
// takes black or white, whichever reads on it, unless the look gives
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
// #float label="Arrive" min=0 max=1 default=1
uniform float uArrive;
// #float label="Grow" min=0 max=1 default=1
uniform float uGrow;

vec4 pillOver(vec4 word, float pad) {
  vec4 box = grow(word, pad);
  vec2 middle = box.xy + 0.5 * box.zw, size = box.zw * clamp(uGrow, 0.0, 1.0);
  return vec4(middle - 0.5 * size, size);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  if (!iHasSaid || uGrow <= 0.0) return;
  vec2 rest = saidRest(fragCoord);
  float pad = uPadding * iEm, radius = uRadius * iEm * clamp(uGrow, 0.0, 1.0), inside = 0.0;
  vec4 opened = mix(iSaidFrom, iSaidTo, saidSlide(saidValueAt(uArrive, 0.0)));
  vec4 closed = mix(iSaidFrom, iSaidTo, saidSlide(saidValue(uArrive)));
  int steps = exposureSteps(max(length(closed.xy - opened.xy), length(closed.xy + closed.zw - opened.xy - opened.zw)));
  vec4 there = pillOver(iSaidTo, pad);
  for (int i = 0; i < steps; ++i) {
    float arrive = saidValueAt(uArrive, exposureShare(i, steps));
    vec4 box = pillOver(mix(iSaidFrom, iSaidTo, saidSlide(arrive)), pad);
    float leaving = edge(boxDistance(rest, box, radius)), arrived = edge(boxDistance(rest, there, radius));
    inside += mix(leaving, arrived, saidCross(arrive));
  }
  inside /= float(steps);
  // Solid as it moves from word to word, fading only with the whole text, so
  // it never dims while a word that comes on as it is said fades in.
  vec4 pill = over(premultiplied(iSaidColor) * textMasks(fragCoord).r, premultiplied(uColor) * iOpacity);
  fragColor = mix(fragColor, pill, inside);
}
