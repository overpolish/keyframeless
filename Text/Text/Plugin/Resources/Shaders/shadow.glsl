// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Shadow" symbol="shadow"
// The type's shadow, cast from the face and the look's outline together,
// falling its distance at its angle clockwise from straight up (180 falls
// straight down), its edge spread over its softness.

// #color label="Color" default="#00000066"
uniform vec4 uColor;
// #float label="Angle" min=0 max=360 default=180
uniform float uAngle;
// #float label="Distance" min=0 max=0.5 default=0.1
uniform float uDistance;
// #float label="Softness" min=0 max=0.6 default=0.15
uniform float uSoftness;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  float angle = radians(uAngle);
  vec2 source = fragCoord - vec2(sin(angle), cos(angle)) * uDistance * iEm;
  float d = max(textDistance(source), 0.0) - iOutline, soft = uSoftness * iEm;
  float cover = soft > 0.0 ? 1.0 - smoothstep(-0.5 * soft, 0.5 * soft, d) : edge(d);
  fragColor = over(premultiplied(uColor) * cover * textNearOpacity(source), below(fragCoord));
}
