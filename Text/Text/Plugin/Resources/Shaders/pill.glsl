// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Pill"
// A box over the word being said, sliding to each word as it is said. The type
// it covers takes black or white, whichever reads on it, unless the look gives
// the said word a colour, so only what the box covers turns as it slides; it
// goes in front of the face.

// #color label="Color" default="#ffd60a"
uniform vec4 uColor;
// #float label="Padding" min=0 max=1 default=0.12
uniform float uPadding;
// #float label="Corners" min=0 max=1 default=0.25
uniform float uRadius;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
  if (!iHasSaid) return;
  vec4 box = grow(mix(iSaidFrom, iSaidTo, iSaidSlide), uPadding * iEm);
  float cover = edge(boxDistance(saidRest(fragCoord), box, uRadius * iEm)) * iSaidOpacity;
  vec4 inked = mix(premultiplied(uColor), premultiplied(iSaidColor), textMasks(fragCoord).r);
  fragColor = over(inked * cover, fragColor);
}
