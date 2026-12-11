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

// Matches RSMaskUniforms in RSMask.m.
struct RSMaskUniforms {
  float4 colour;
  uint2 origin;
};

// Fills the scissored part of the target that starts at `origin` with the
// colour, premultiplied by its alpha and the mask's coverage.
fragment float4 RSMaskFragment(RSVertexOut in [[stage_in]],
                               texture2d<float, access::read> mask [[texture(0)]],
                               constant RSMaskUniforms &uniforms [[buffer(0)]]) {
  float coverage = mask.read(uint2(in.position.xy) - uniforms.origin).r * uniforms.colour.a;
  return float4(uniforms.colour.rgb * coverage, coverage);
}
