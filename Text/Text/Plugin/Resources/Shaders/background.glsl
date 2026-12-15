// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Background" symbol="rectangle.fill"
// A box past the text on every side with rounded corners: one behind the
// block, or one behind each line, as captions are set. It moves and fades
// with the whole text.

// #color label="Color" default="#0000009e"
uniform vec4 uColor;
// #float label="Padding" min=0 max=1 default=0.2 pads
uniform float uPadding;
// #float label="Corners" min=0 max=1 default=0.1
uniform float uRadius;
// #bool label="Per Line" default=false
uniform bool uPerLine;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 p = wholeRest(fragCoord);
  float padding = uPadding * iEm, radius = uRadius * iEm, d = ssFar;
  if (uPerLine) {
    for (int i = 0; i < iLineCount; ++i)
      if (iLine(i).z > 0.0) d = min(d, boxDistance(p, grow(iLine(i), padding), radius));
  } else {
    d = boxDistance(p, grow(iBox, padding), radius);
  }
  fragColor = over(premultiplied(uColor) * edge(d) * iOpacity, below(fragCoord));
}
