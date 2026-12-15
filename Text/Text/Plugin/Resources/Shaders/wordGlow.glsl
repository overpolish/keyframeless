// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Word Glow" symbol="sparkles"
// Light around the word being said, coming up as it is said while the light
// on the word before dies away. Arrive is how far the light has come over,
// which a Word by Word track moves from 0 to 1 as each word is said.

// #color label="Color" default="#ffd60a"
uniform vec4 uColor;
// #float label="Radius" min=0 max=1 default=0.35
uniform float uRadius;
// #float label="Arrive" min=0 max=1 default=1
uniform float uArrive;

float glowAt(float d) {
  float radius = uRadius * iEm;
  return radius > 0.0 ? 1.0 - smoothstep(0.3 * radius, radius, d - iOutline) : edge(d - iOutline);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  if (!iHasSaid) return;
  float fade = saidFade(saidValue(uArrive));
  float cover = fade * glowAt(saidDistance(fragCoord)) * saidNearOpacity(fragCoord) +
                (1.0 - fade) * glowAt(previousDistance(fragCoord)) * previousNearOpacity(fragCoord);
  fragColor = over(premultiplied(uColor) * cover, fragColor);
}
