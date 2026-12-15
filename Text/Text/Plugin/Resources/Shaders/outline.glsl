// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Outline" symbol="pencil.and.outline"
// A line around each glyph, its width showing outside the glyph.

// #color label="Color" default="#000000"
uniform vec4 uColor;
// #float label="Width" min=0 max=0.3 default=0.05
uniform float uWidth;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  float width = uWidth * iEm;
  float cover = width > 0.0 ? edge(textDistance(fragCoord) - width) * textNearOpacity(fragCoord) : 0.0;
  fragColor = over(premultiplied(uColor) * cover, below(fragCoord));
}
