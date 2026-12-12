// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Pen"
// The text written with a pen as the clip starts, for a font that has a stroke
// font, such as EMS Allure: the pen follows each letter's strokes in the order a
// hand draws them, word after word, in the clip's Color, at a steady pace.
// The nib is broad, held at an angle as a calligraphy pen is: strokes along
// its edge come out thin and strokes across it full width. Written whole on a
// still or with Animate In off. A font without strokes shows nothing here.

// #float label="Width" min=0 max=0.3 default=0.09
uniform float uWidth;
// #float label="Nib Angle" min=0 max=180 default=35
uniform float uNibAngle;
// #float label="Contrast" min=0 max=0.9 default=0.65
uniform float uContrast;
// #float label="Write Time" min=0.2 max=10 default=2.4
uniform float uWriteTime;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec4 under = below(fragCoord);
  // How much of the nib's edge lies across the nearest stroke sets the
  // stroke's width there.
  float across = abs(sin(strokeDirection(fragCoord) - radians(uNibAngle)));
  float radius = 0.5 * uWidth * iEm * mix(1.0 - uContrast, 1.0, across);
  float ink = edge(strokeDistance(fragCoord) - radius);
  if (ink <= 0.0) {
    fragColor = under;
    return;
  }
  // A still, or a clip with Animate In off, shows the text written.
  float written = 1.0;
  if (iInEnd > -1000.0 && uWriteTime > 0.0) {
    // The pen's tip is softened over a pixel or so, however long the text;
    // where neighbouring pixels sit nearest different strokes the change
    // jumps, so the softening is kept small.
    float head = clamp(iTime / uWriteTime, 0.0, 1.0), progress = strokeProgress(fragCoord);
    float soft = clamp(fwidth(progress) * 1.5, 1e-5, 0.003);
    written = head >= 1.0 ? 1.0 : clamp((head - progress) / soft + 0.5, 0.0, 1.0);
  }
  fragColor = over(premultiplied(iTextColor) * ink * written * iOpacity, under);
}
