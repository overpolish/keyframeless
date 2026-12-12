// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Label"
// A solid rounded box behind the text with a tail drawn out to its tip, which
// can be dragged on the picture to point at what the label is about. It moves
// and fades with the whole text.

// #color label="Color" default="#ffcc00"
uniform vec4 uColor;
// #float label="Padding" min=0 max=1 default=0.3
uniform float uPadding;
// #float label="Corners" min=0 max=1 default=0.25
uniform float uRadius;
// #float label="Tail Width" min=0 max=2 default=0.6
uniform float uTailWidth;
// #point label="Tip" default="0,-2.2"
uniform vec2 uTip;

// Distance to a triangle, negative inside (after Inigo Quilez's sdTriangle,
// MIT licence).
float triangleDistance(vec2 p, vec2 a, vec2 b, vec2 c) {
  vec2 e0 = b - a, e1 = c - b, e2 = a - c;
  vec2 v0 = p - a, v1 = p - b, v2 = p - c;
  vec2 q0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0.0, 1.0);
  vec2 q1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0.0, 1.0);
  vec2 q2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0.0, 1.0);
  float s = sign(e0.x * e2.y - e0.y * e2.x);
  vec2 d = min(min(vec2(dot(q0, q0), s * (v0.x * e0.y - v0.y * e0.x)),
                   vec2(dot(q1, q1), s * (v1.x * e1.y - v1.y * e1.x))),
               vec2(dot(q2, q2), s * (v2.x * e2.y - v2.y * e2.x)));
  return -sqrt(d.x) * sign(d.y);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 p = wholeRest(fragCoord);
  vec4 box = grow(iBox, uPadding * iEm);
  float d = boxDistance(p, box, uRadius * iEm);
  // The tail starts at the box's centre, so the box hides its base and it
  // leaves the box wherever the tip is.
  vec2 centre = box.xy + 0.5 * box.zw, toward = uTip - centre;
  if (length(toward) > 0.0 && uTailWidth > 0.0) {
    vec2 across = normalize(vec2(-toward.y, toward.x)) * 0.5 * uTailWidth * iEm;
    d = min(d, triangleDistance(p, centre - across, centre + across, uTip));
  }
  fragColor = over(premultiplied(uColor) * edge(d) * iOpacity, below(fragCoord));
}
