// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Label"
// A solid rounded box behind the text with a tail drawn out to its tip, which
// can be dragged on the picture to point at what the label is about. The tail
// tapers from a round base hidden inside the box to a rounded tip, and is
// blended into the box so it leaves the edge in a curve. It leaves the edge
// its tip reaches furthest past, sliding along it as the tip moves, and is not
// drawn while the tip is inside the box. Box and tail move and fade with the
// whole text. The shape follows Screenwide's Label.

// #color label="Color" default="#ffcc00"
uniform vec4 uColor;
// #float label="Padding" min=0 max=1 default=0.3
uniform float uPadding;
// #float label="Corners" min=0 max=1 default=0.25
uniform float uRadius;
// #float label="Tail Base" min=0 max=2 default=0.5
uniform float uTailBase;
// #float label="Tail Tip" min=0 max=0.5 default=0.04
uniform float uTailTip;
// #float label="Tail Blend" min=0 max=1 default=0.3
uniform float uTailBlend;
// #point label="Tip" default="0,-2.2"
uniform vec2 uTip;

// The distance to a capsule whose ends have different radii, negative inside,
// and a smooth minimum that rounds where two shapes meet over `k`: both after
// Inigo Quilez's distance functions (MIT licence).
float unevenCapsule(vec2 p, vec2 a, vec2 b, float ra, float rb) {
  p -= a;
  b -= a;
  float h = dot(b, b);
  vec2 q = vec2(dot(p, vec2(b.y, -b.x)), dot(p, b)) / h;
  q.x = abs(q.x);
  float lean = ra - rb;
  vec2 c = vec2(sqrt(h - lean * lean), lean);
  float k = c.x * q.y - c.y * q.x, m = dot(c, q), n = dot(q, q);
  if (k < 0.0) return sqrt(h * n) - ra;
  if (k > c.x) return sqrt(h * (n + 1.0 - 2.0 * q.y)) - rb;
  return m - ra;
}

float smoothMinimum(float a, float b, float k) {
  if (k <= 0.0) return min(a, b);
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - h * h * k * 0.25;
}

// The box with its tail, as a distance from the edge.
float labelDistance(vec2 p) {
  vec4 box = grow(iBox, uPadding * iEm);
  float d = boxDistance(p, box, uRadius * iEm);
  vec2 halfSize = 0.5 * box.zw, centre = box.xy + halfSize;
  vec2 past = max(abs(uTip - centre) - halfSize, 0.0);
  if (past.x <= 0.0 && past.y <= 0.0) return d;
  float baseRadius = min(uTailBase * iEm, min(halfSize.x, halfSize.y)), blend = uTailBlend * iEm;
  // The base sits a base radius inside the edge the tail leaves, and further
  // than the blend from the edges beside it, where a grazing base circle
  // would swell the blend into a bulge.
  bool leavesSide = past.x >= past.y;
  float inset = baseRadius + blend;
  vec2 base;
  if (leavesSide) {
    float exitSign = uTip.x < centre.x ? -1.0 : 1.0;
    float low = box.y + inset, high = box.y + box.w - inset;
    base = vec2(centre.x + exitSign * (halfSize.x - baseRadius), low > high ? centre.y : clamp(uTip.y, low, high));
  } else {
    float exitSign = uTip.y < centre.y ? -1.0 : 1.0;
    float low = box.x + inset, high = box.x + box.z - inset;
    base = vec2(low > high ? centre.x : clamp(uTip.x, low, high), centre.y + exitSign * (halfSize.y - baseRadius));
  }
  vec2 reach = uTip - base;
  float span = length(reach), tipRadius = min(uTailTip * iEm, baseRadius);
  if (span <= baseRadius - tipRadius) return d;
  vec2 tipCentre = uTip - reach * (tipRadius / span);
  return smoothMinimum(d, unevenCapsule(p, base, tipCentre, baseRadius, tipRadius), blend);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  float d = labelDistance(wholeRest(fragCoord));
  fragColor = over(premultiplied(uColor) * edge(d) * iOpacity, below(fragCoord));
}
