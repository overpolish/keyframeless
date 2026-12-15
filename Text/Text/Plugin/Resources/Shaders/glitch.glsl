// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Glitch" symbol="waveform.path"
// Breaks up everything below it a dozen times a second: bands slip sideways
// and the red and blue split away from the green, more often and further
// with Amount. Put it above the layers it should break.

// #float label="Amount" min=0 max=1 default=0.6
uniform float uAmount;
// #float label="Speed" min=0 max=4 default=1
uniform float uSpeed;
// #float label="Split" min=0 max=0.3 default=0.05
uniform float uSplit;
// #float label="Band Height" min=0.05 max=1 default=0.18
uniform float uBand;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  float tick = floor(iTime * 12.0 * uSpeed);
  // Some ticks break, the rest hold still, so the type reads between bursts.
  float burst = step(1.0 - 0.7 * uAmount, random(vec2(tick, 1.7)));
  float band = floor(fragCoord.y / (uBand * iEm));
  float slips = step(0.55, random(vec2(band * 3.1, tick)));
  float shift = (random(vec2(band, tick)) - 0.5) * uAmount * iEm * burst * slips;
  vec2 p = fragCoord - vec2(shift, 0.0);
  float split = uSplit * iEm * (0.3 + burst);
  vec4 red = below(p + vec2(split, 0.0)), green = below(p), blue = below(p - vec2(split, 0.0));
  fragColor = vec4(red.r, green.g, blue.b, max(max(red.a, green.a), blue.a));
}
