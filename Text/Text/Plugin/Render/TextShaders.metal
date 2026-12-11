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

// Signed distance from `p` to a rounded rectangle centred on the origin with
// half-size `extent` and corner radius `radius`: negative inside.
static float roundedBoxDistance(float2 p, float2 extent, float radius) {
  float2 q = abs(p) - (extent - radius);
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

// The whole outline from one quad over the box: each pixel measures its
// distance to the box's rounded outline, so the line and its dark edge are
// each one band, with no seams or doubled corners where pieces of them would
// overlap. The box is measured in its own axes, taken from its corners, so it
// follows the host's rotation and scale of the layer. The texture's first row
// is the canvas's bottom (docs/host/on-screen-controls.md), so a fragment's
// position is its canvas position.
fragment half4 textControlBox(TextVertexOut in [[stage_in]], constant TextControlBox &box [[buffer(0)]]) {
  float2 across = box.corners[1] - box.corners[0], up = box.corners[3] - box.corners[0];
  float2 extent = float2(length(across), length(up)) * 0.5;
  float2 centre = box.corners[0] + (across + up) * 0.5;
  float2 offset = in.position.xy - centre;
  float2 local = float2(dot(offset, across / max(2.0 * extent.x, 1e-6)), dot(offset, up / max(2.0 * extent.y, 1e-6)));
  float radius = min(box.cornerRadius, min(extent.x, extent.y));
  float distance = abs(roundedBoxDistance(local, extent, radius));
  float core = box.lineWidth * 0.5;
  float coverage = clamp(core + box.edgeWidth - distance + 0.5, 0.0, 1.0);
  if (coverage <= 0.0) discard_fragment();
  // The line over its dark edge, the whole faded by the edge's coverage. The
  // host composites the control's pixels as straight alpha
  // (docs/host/on-screen-controls.md), so the colour is returned
  // unpremultiplied.
  float line = clamp(core - distance + 0.5, 0.0, 1.0) * box.lineColour.a;
  float alpha = line + box.edgeColour.a * (1.0 - line);
  float3 colour = (box.lineColour.rgb * line + box.edgeColour.rgb * box.edgeColour.a * (1.0 - line)) / max(alpha, 1e-6);
  return half4(half3(colour), half(alpha * coverage));
}
