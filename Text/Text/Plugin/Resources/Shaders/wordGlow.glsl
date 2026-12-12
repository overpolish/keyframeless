// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Word Glow"
// Light around the word being said, coming up as it is said while the light
// on the word before dies away.

// #color label="Color" default="#ffd60a"
uniform vec4 uColor;
// #float label="Radius" min=0 max=1 default=0.35
uniform float uRadius;

float glowAt(float d) {
  float radius = uRadius * iEm;
  return radius > 0.0 ? 1.0 - smoothstep(0.3 * radius, radius, d - iOutline) : edge(d - iOutline);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  if (!iHasSaid) return;
  float cover = iSaidFade * glowAt(saidDistance(fragCoord)) * saidNearOpacity(fragCoord) +
                (1.0 - iSaidFade) * glowAt(previousDistance(fragCoord)) * previousNearOpacity(fragCoord);
  fragColor = over(premultiplied(uColor) * cover, fragColor);
}
