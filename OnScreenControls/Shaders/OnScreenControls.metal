/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

// OnScreenControls' shaders. A plugin compiles them into its own default
// library by including this file once from one of its .metal sources, with
// this directory and the package's include directory on its Metal header
// search path.

#include <metal_stdlib>
using namespace metal;

#include "OSCShaderTypes.h"

struct OSCVertexOut {
  float4 position [[position]];
};

// Control geometry arrives already in normalized device coordinates
// (ControlCoveringQuad).
vertex OSCVertexOut OSCControlVertex(uint vertexID [[vertex_id]], constant float2 *positions [[buffer(0)]]) {
  return {float4(positions[vertexID], 0.0, 1.0)};
}

// Signed distance from `p` to a rounded rectangle centred on the origin with
// half-size `extent` and corner radius `radius`: negative inside.
static float OSCRoundedBoxDistance(float2 p, float2 extent, float radius) {
  float2 q = abs(p) - (extent - radius);
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

// A whole box outline from one quad over it: each pixel measures its distance
// to the box's rounded outline, so the line and its dark edge are each one
// band, with no seams or doubled corners where pieces of them would overlap.
// The box is measured in its own axes, taken from its corners, so it follows
// the host's rotation and scale of the layer. The texture's first row is the
// canvas's bottom (docs/host/on-screen-controls.md), so a fragment's position
// is its canvas position.
fragment half4 OSCBoxFragment(OSCVertexOut in [[stage_in]], constant OSCBoxShape &box [[buffer(0)]]) {
  float2 across = box.corners[1] - box.corners[0], up = box.corners[3] - box.corners[0];
  float2 extent = float2(length(across), length(up)) * 0.5;
  float2 centre = box.corners[0] + (across + up) * 0.5;
  float2 offset = in.position.xy - centre;
  float2 local = float2(dot(offset, across / max(2.0 * extent.x, 1e-6)), dot(offset, up / max(2.0 * extent.y, 1e-6)));
  float radius = min(box.cornerRadius, min(extent.x, extent.y));
  float distance = abs(OSCRoundedBoxDistance(local, extent, radius));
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

// A handle: a capsule filled in its colour with a dark edge outside, from one
// quad over it. The capsule is measured in its own axis, so a pill lies along
// its side however the host turns the layer.
fragment half4 OSCHandleFragment(OSCVertexOut in [[stage_in]], constant OSCHandleShape &handle [[buffer(0)]]) {
  float2 offset = in.position.xy - handle.centre;
  float2 local = float2(dot(offset, handle.axis), dot(offset, float2(-handle.axis.y, handle.axis.x)));
  float straight = max(handle.length - handle.thickness, 0.0) * 0.5;
  local.x -= clamp(local.x, -straight, straight);
  float distance = length(local) - handle.thickness * 0.5;
  float coverage = clamp(handle.edgeWidth - distance + 0.5, 0.0, 1.0);
  if (coverage <= 0.0) discard_fragment();
  // Fill over the edge, returned unpremultiplied like the box outline.
  float fill = clamp(0.5 - distance, 0.0, 1.0) * handle.fillColour.a;
  float alpha = fill + handle.edgeColour.a * (1.0 - fill);
  float3 colour =
      (handle.fillColour.rgb * fill + handle.edgeColour.rgb * handle.edgeColour.a * (1.0 - fill)) / max(alpha, 1e-6);
  return half4(half3(colour), half(alpha * coverage));
}

// A filled shape, from one quad over it: each pixel measures its distance to
// the shape's edges in the shape's own axes, so a turned caret or selection
// keeps clean edges.
fragment half4 OSCFillFragment(OSCVertexOut in [[stage_in]], constant OSCFillShape &shape [[buffer(0)]]) {
  float2 across = shape.corners[1] - shape.corners[0], up = shape.corners[3] - shape.corners[0];
  float2 extent = float2(length(across), length(up)) * 0.5;
  float2 offset = in.position.xy - (shape.corners[0] + (across + up) * 0.5);
  float2 local = float2(dot(offset, across / max(2.0 * extent.x, 1e-6)), dot(offset, up / max(2.0 * extent.y, 1e-6)));
  float2 outside = abs(local) - extent;
  float distance = max(outside.x, outside.y);
  float coverage = clamp(0.5 - distance, 0.0, 1.0);
  if (coverage <= 0.0) discard_fragment();
  return half4(half3(shape.colour.rgb), half(shape.colour.a * coverage));
}
