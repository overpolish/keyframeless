// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Gradient" symbol="circle.lefthalf.filled"
// The type filled with a blend from one colour to another across the text's
// box, at an angle (0 runs from top to bottom).

// #color label="From" default="#ffd60a"
uniform vec4 uFrom;
// #color label="To" default="#ff3d71"
uniform vec4 uTo;
// #float label="Angle" min=0 max=360 default=0
uniform float uAngle;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  float angle = radians(uAngle);
  vec2 down = vec2(sin(angle), -cos(angle));
  vec2 halfSize = 0.5 * iBox.zw;
  // How far along the angle the box reaches either side of its centre.
  float span = max(abs(down.x) * halfSize.x + abs(down.y) * halfSize.y, 1.0);
  float t = clamp(0.5 + dot(wholeRest(fragCoord) - iBox.xy - halfSize, down) / (2.0 * span), 0.0, 1.0);
  vec4 fill = premultiplied(mix(uFrom, uTo, t)) * textMasks(fragCoord).r;
  fragColor = over(fill, below(fragCoord));
}
