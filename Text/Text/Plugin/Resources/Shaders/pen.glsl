// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Pen"
// The text written with a pen as the clip starts, for a font that has a stroke
// font, such as EMS Allure: the pen follows each letter's strokes in the order a
// hand draws them, word after word, in the clip's Color, at a steady pace,
// one even width with round ends and a round pen tip, as clean as type.
// Contrast gives it a broad nib held at Nib Angle instead: strokes along the
// nib's edge come out thinner. Written whole on a still or with Animate In
// off. A font without strokes shows nothing here.

// #float label="Width" min=0 max=0.3 default=0.09
uniform float uWidth;
// #float label="Write Time" min=0.2 max=10 default=2.4
uniform float uWriteTime;
// #float label="Contrast" min=0 max=0.9 default=0
uniform float uContrast;
// #float label="Nib Angle" min=0 max=180 default=35
uniform float uNibAngle;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec4 under = below(fragCoord);
  // A still, or a clip with Animate In off, shows the text written.
  float upTo = 2.0;
  if (iInEnd > -1000.0 && uWriteTime > 0.0 && iTime < uWriteTime) upTo = iTime / uWriteTime;
  if (upTo <= 0.0) {
    fragColor = under;
    return;
  }
  float radius = 0.5 * uWidth * iEm;
  if (uContrast > 0.0) radius *= mix(1.0 - uContrast, 1.0, abs(sin(strokeDirection(fragCoord) - radians(uNibAngle))));
  float ink = edge(strokeWrittenDistance(fragCoord, upTo) - radius);
  fragColor = over(premultiplied(iTextColor) * ink * iOpacity, under);
}
