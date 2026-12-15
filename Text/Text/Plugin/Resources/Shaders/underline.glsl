// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Underline" symbol="underline"
// A line under the word being said, as wide as the word, moving to each word
// as it is said: sliding along a line, and crossing over, fading out and in,
// to a word on another line. Arrive is how far it has come from the word
// before, which a Word by Word track moves from 0 to 1 as each word is said;
// Draw is how much of the line shows, which in and out tracks can draw on
// from its left and take off from its left in turn. It stays solid from word to word, fading only
// with the whole text.

// #color label="Color" default="#ffd60a"
uniform vec4 uColor;
// #float label="Thickness" min=0 max=0.3 default=0.08
uniform float uThickness;
// #float label="Below" min=0 max=0.5 default=0.17
uniform float uBelow;
// #float label="Arrive" min=0 max=1 default=1
uniform float uArrive;
// #float label="Draw" min=0 max=1 default=1
uniform float uDraw;

// Drawn from its left, and once the text starts to go off, taken away from
// its left too, so the line carries on the way it was drawn as it goes.
vec4 lineUnder(vec4 word, float baseline, float em) {
  float thickness = uThickness * em, drawn = clamp(uDraw, 0.0, 1.0);
  float x = iTime >= iOutStart ? word.x + word.z * (1.0 - drawn) : word.x;
  return vec4(x, baseline - uBelow * em - 0.5 * thickness, word.z * drawn, thickness);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  if (!iHasSaid || uThickness <= 0.0 || uDraw <= 0.0) return;
  vec4 from = lineUnder(iSaidFrom, iSaidLine.x, iSaidLine.y), to = lineUnder(iSaidTo, iSaidLine.z, iSaidLine.w);
  vec2 rest = saidRest(fragCoord);
  vec4 opened = mix(from, to, saidSlide(saidValueAt(uArrive, 0.0))), closed = mix(from, to, saidSlide(saidValue(uArrive)));
  int steps = exposureSteps(max(length(closed.xy - opened.xy), length(closed.xy + closed.zw - opened.xy - opened.zw)));
  float cover = 0.0;
  for (int i = 0; i < steps; ++i) {
    float arrive = saidValueAt(uArrive, exposureShare(i, steps));
    vec4 line = mix(from, to, saidSlide(arrive));
    float leaving = edge(boxDistance(rest, line, 0.5 * line.w)), arrived = edge(boxDistance(rest, to, 0.5 * to.w));
    cover += mix(leaving, arrived, saidCross(arrive));
  }
  // Solid as it moves from word to word, fading only with the whole text, so
  // it never dims while a word that comes on as it is said fades in.
  cover *= iOpacity / float(steps);
  fragColor = over(premultiplied(uColor) * cover, fragColor);
}
