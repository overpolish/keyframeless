/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// RenderSupport's shaders. A plugin compiles them into its own default
// library by including this file once from one of its .metal sources, with
// this directory on its Metal header search path.

#include <metal_stdlib>
using namespace metal;

struct RSVertexOut {
  float4 position [[position]];
};

// One triangle that covers the whole target, from the vertex index alone.
vertex RSVertexOut RSFullScreenVertex(uint vertexID [[vertex_id]]) {
  float2 corner = float2((vertexID << 1) & 2, vertexID & 2);
  return {float4(corner * 2.0 - 1.0, 0.0, 1.0)};
}

// Copies a raster pixel for pixel into the scissored part of the target that
// starts at `origin`.
fragment half4 RSRasterFragment(RSVertexOut in [[stage_in]],
                                texture2d<half, access::read> raster [[texture(0)]],
                                constant uint2 &origin [[buffer(0)]]) {
  return raster.read(uint2(in.position.xy) - origin);
}
