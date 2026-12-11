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

// The whole outline from one quad over the box: each pixel measures its
// distance to the nearest side, so the line and its dark edge are each one
// band, with no seams or doubled corners where pieces of them would overlap.
// The texture's first row is the canvas's bottom
// (docs/host/on-screen-controls.md), so a fragment's position is its canvas
// position.
fragment half4 textControlBox(TextVertexOut in [[stage_in]], constant TextControlBox &box [[buffer(0)]]) {
  float2 p = in.position.xy;
  float distance = INFINITY;
  for (int i = 0; i < 4; ++i) distance = min(distance, distanceToSegment(p, box.corners[i], box.corners[(i + 1) % 4]));
  float core = box.lineWidth * 0.5;
  float edge = clamp(core + box.haloWidth - distance + 0.5, 0.0, 1.0);
  if (edge <= 0.0) discard_fragment();
  // The line over its dark edge, the whole faded by the edge's coverage. The
  // host composites the control's pixels as straight alpha
  // (docs/host/on-screen-controls.md), so the colour is returned
  // unpremultiplied.
  float line = clamp(core - distance + 0.5, 0.0, 1.0) * box.lineColour.a;
  float alpha = line + box.haloColour.a * (1.0 - line);
  float3 colour = (box.lineColour.rgb * line + box.haloColour.rgb * box.haloColour.a * (1.0 - line)) / max(alpha, 1e-6);
  return half4(half3(colour), half(alpha * edge));
}
