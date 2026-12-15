// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Label" symbol="text.bubble"
// A solid rounded box behind the text with a tail drawn out to its tip, which
// can be dragged on the picture to point at what the label is about. The tail
// tapers from a round base hidden inside the box to a rounded tip, and is
// blended into the box so it leaves the edge in a curve. It leaves the edge
// its tip reaches furthest past, sliding along it as the tip moves, and is not
// drawn while the tip is inside the box. Box and tail move and fade with the
// whole text. Once the text has arrived the tail draws out of the box to its
// tip, and draws back in before the text leaves, so a long tail never sweeps
// in or out with the box; a longer tail takes longer, and blurs as it moves.
// The shape and its timing follow Screenwide's Label.

// #color label="Color" default="#ffcc00"
uniform vec4 uColor;
// #float label="Padding" min=0 max=1 default=0.3 pads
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
// #float label="Draw Out" min=0 max=1 default=0.28
uniform float uDrawOut;

// How long a tail takes to draw out, for one three ems long: a tail `span`
// long takes that grown by the square root of its share of three ems, from
// 0.2 to 0.9 seconds, and draws back in a little quicker. A clip too short for
// both shortens them alike.
const float drawShortest = 0.2, drawLongest = 0.9, drawBackShare = 240.0 / 280.0;

float easeOutCubic(float t) { return 1.0 - pow(1.0 - t, 3.0); }
float easeInOutCubic(float t) { return t < 0.5 ? 4.0 * t * t * t : 1.0 - pow(-2.0 * t + 2.0, 3.0) / 2.0; }

// How far the tail is drawn out at `time`, 0 inside the box to 1 at its tip.
float drawnOut(float span, float time) {
  if (uDrawOut <= 0.0) return 1.0;
  float forth = clamp(uDrawOut * sqrt(span / (3.0 * iEm)), drawShortest, drawLongest);
  float back = forth * drawBackShare;
  float room = iOutStart - iInEnd, fit = room > 0.0 ? min(room / (forth + back), 1.0) : 0.0;
  forth *= fit;
  back *= fit;
  float drawing = forth > 0.0 ? easeOutCubic(clamp((time - iInEnd) / forth, 0.0, 1.0)) : 1.0;
  float withdrawn = back > 0.0 ? easeInOutCubic(clamp((time - (iOutStart - back)) / back, 0.0, 1.0)) : 0.0;
  return drawing * (1.0 - withdrawn);
}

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

struct Tail {
  vec2 base, tip;
  float baseRadius, tipRadius, blend, span;
};

// The tail the box puts out towards the tip, whole: it leaves the edge the tip
// reaches furthest past. False while the tip is inside the box or too near it
// for a tail.
bool fullTail(vec4 box, out Tail tail) {
  vec2 halfSize = 0.5 * box.zw, centre = box.xy + halfSize;
  vec2 past = max(abs(uTip - centre) - halfSize, 0.0);
  tail = Tail(vec2(0.0), vec2(0.0), 0.0, 0.0, 0.0, 0.0);
  if (past.x <= 0.0 && past.y <= 0.0) return false;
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
  if (span <= baseRadius - tipRadius) return false;
  tail = Tail(base, uTip - reach * (tipRadius / span), baseRadius, tipRadius, blend, span);
  return true;
}

// The box, `fromBox` from its edge, with its tail drawn out `drawn` of the
// way, as a distance from the edge. A part-drawn tail is the whole taper cut short, its end rounded.
float labelDistance(vec2 p, float fromBox, Tail tail, float drawn) {
  vec2 end = mix(tail.base, tail.tip, drawn);
  float endRadius = mix(tail.baseRadius, tail.tipRadius, drawn);
  if (distance(tail.base, end) <= tail.baseRadius - endRadius) return fromBox;
  return smoothMinimum(fromBox, unevenCapsule(p, tail.base, end, tail.baseRadius, endRadius), tail.blend);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 p = wholeRest(fragCoord);
  vec4 box = grow(iBox, uPadding * iEm);
  float d = boxDistance(p, box, uRadius * iEm), cover = edge(d);
  Tail tail;
  if (fullTail(box, tail)) {
    // A tail drawing out while the shutter is open is drawn at as many
    // moments as keep its end under a pixel from one to the next.
    float opened = drawnOut(tail.span, iTime - iExposure), closed = drawnOut(tail.span, iTime);
    int steps = exposureSteps(abs(closed - opened) * tail.span);
    cover = 0.0;
    for (int i = 0; i < steps; ++i) cover += edge(labelDistance(p, d, tail, drawnOut(tail.span, exposureTimeAt(i, steps))));
    cover /= float(steps);
  }
  fragColor = over(premultiplied(uColor) * cover * iOpacity, below(fragCoord));
}
