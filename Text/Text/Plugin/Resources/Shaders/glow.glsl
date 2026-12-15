// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Glow" symbol="sun.max"
// Light around the type and the look's outline, solid for the first part of
// its radius so the type reads as lit, then fading out over the rest.

// #color label="Color" default="#ffffff"
uniform vec4 uColor;
// #float label="Radius" min=0 max=1 default=0.3
uniform float uRadius;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  float radius = uRadius * iEm, d = textDistance(fragCoord) - iOutline;
  float cover = radius > 0.0 ? 1.0 - smoothstep(0.3 * radius, radius, d) : edge(d);
  fragColor = over(premultiplied(uColor) * cover * textNearOpacity(fragCoord), below(fragCoord));
}
