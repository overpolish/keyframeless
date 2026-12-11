/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#include <metal_stdlib>
using namespace metal;

struct TextVertexOut {
  float4 position [[position]];
};

// One triangle that covers the whole target, from the vertex index alone.
vertex TextVertexOut textVertex(uint vertexID [[vertex_id]]) {
  float2 corner = float2((vertexID << 1) & 2, vertexID & 2);
  return {float4(corner * 2.0 - 1.0, 0.0, 1.0)};
}

// Copies the rasterized tile pixel for pixel. Going through a draw rather than
// a blit lets the host choose any output pixel format.
fragment half4 textFragment(TextVertexOut in [[stage_in]],
                            texture2d<half, access::read> raster [[texture(0)]]) {
  return raster.read(uint2(in.position.xy));
}

// On-screen control geometry arrives already in normalized device
// coordinates, one solid colour per draw.
vertex TextVertexOut textControlVertex(uint vertexID [[vertex_id]],
                                       constant float2 *positions [[buffer(0)]]) {
  return {float4(positions[vertexID], 0.0, 1.0)};
}

fragment half4 textControlFragment(constant float4 &colour [[buffer(0)]]) {
  return half4(colour);
}
