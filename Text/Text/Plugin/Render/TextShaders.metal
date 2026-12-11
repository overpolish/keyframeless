/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#include <metal_stdlib>
using namespace metal;

#include "TextShaderTypes.h"

struct TextVertexOut {
  float4 position [[position]];
};

// One triangle that covers the whole target, from the vertex index alone.
vertex TextVertexOut textVertex(uint vertexID [[vertex_id]]) {
  float2 corner = float2((vertexID << 1) & 2, vertexID & 2);
  return {float4(corner * 2.0 - 1.0, 0.0, 1.0)};
}

// Copies the rasterized region pixel for pixel into the scissored part of the
// tile starting at `origin`. Going through a draw rather than a blit lets the
// host choose any output pixel format.
fragment half4 textFragment(TextVertexOut in [[stage_in]],
                            texture2d<half, access::read> raster [[texture(0)]],
                            constant uint2 &origin [[buffer(0)]]) {
  return raster.read(uint2(in.position.xy) - origin);
}

// On-screen control geometry arrives already in normalized device
// coordinates.
vertex TextVertexOut textControlVertex(uint vertexID [[vertex_id]],
                                       constant float2 *positions [[buffer(0)]]) {
  return {float4(positions[vertexID], 0.0, 1.0)};
}

static float distanceToSegment(float2 p, float2 a, float2 b) {
  float2 ab = b - a;
  float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
  return length(p - (a + ab * t));
}

static float cross2(float2 a, float2 b) {
  return a.x * b.y - a.y * b.x;
}

// The whole outline from one quad over the box: each pixel measures its
// distance to the nearest side, so the line, its dark edge and the hover band
// are each one band, with no seams or doubled corners where pieces of them
// would overlap. The hover band only reaches outwards, so the text inside the
// box stays untinted. The texture's first row is the canvas's bottom
// (docs/host/on-screen-controls.md), so a fragment's position is its canvas
// position.
fragment half4 textControlBox(TextVertexOut in [[stage_in]], constant TextControlBox &box [[buffer(0)]]) {
  float2 p = in.position.xy;
  float distance = INFINITY;
  int left = 0, right = 0;
  for (int i = 0; i < 4; ++i) {
    float2 a = box.corners[i], b = box.corners[(i + 1) % 4];
    distance = min(distance, distanceToSegment(p, a, b));
    float side = cross2(b - a, p - a);
    left += side > 0.0;
    right += side < 0.0;
  }
  // Inside when the point is on the same side of every edge, whichever way
  // round the host's transform has turned the corners.
  float outward = (left == 0 || right == 0) ? -distance : distance;
  float core = box.lineWidth * 0.5;

  float4 stroke = mix(box.haloColour, box.lineColour, clamp(core - distance + 0.5, 0.0, 1.0));
  stroke.a *= clamp(core + box.haloWidth - distance + 0.5, 0.0, 1.0);
  float4 hover = box.hoverColour;
  hover.a *= box.hoverWidth > 0.0
                 ? clamp(outward - core + 0.5, 0.0, 1.0) * clamp(core + box.hoverWidth - outward + 0.5, 0.0, 1.0)
                 : 0.0;

  // The stroke over the hover band. The host composites the control's pixels
  // as straight alpha (docs/host/on-screen-controls.md), so the colour is
  // returned unpremultiplied.
  float alpha = stroke.a + hover.a * (1.0 - stroke.a);
  if (alpha <= 0.0) discard_fragment();
  float3 colour = (stroke.rgb * stroke.a + hover.rgb * hover.a * (1.0 - stroke.a)) / alpha;
  return half4(half3(colour), half(alpha));
}
