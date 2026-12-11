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
