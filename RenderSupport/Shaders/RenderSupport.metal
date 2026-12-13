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

// The source's first pixel lands at `origin` in the destination.
fragment float4 RSCopyFragment(RSVertexOut in [[stage_in]], texture2d<float, access::read> source [[texture(0)]],
                               constant uint2 &origin [[buffer(0)]]) {
  return source.read(uint2(in.position.xy) - origin);
}

// Premultiplied linear in, premultiplied sRGB out: the colour is taken out
// of its coverage, encoded, and multiplied back, as a gamma buffer holds it.
fragment float4 RSCopySRGBFragment(RSVertexOut in [[stage_in]], texture2d<float, access::read> source [[texture(0)]],
                                   constant uint2 &origin [[buffer(0)]]) {
  float4 colour = source.read(uint2(in.position.xy) - origin);
  float alpha = saturate(colour.a);
  float3 linear = alpha > 0.0 ? saturate(colour.rgb / alpha) : float3(0.0);
  float3 encoded = select(1.055 * pow(linear, float3(1.0 / 2.4)) - 0.055, linear * 12.92, linear <= 0.0031308);
  return float4(encoded * alpha, alpha);
}

// Matches RSDistanceUniforms in RSPasses.m.
struct RSDistanceUniforms {
  uint2 channels;
  float reach;
};

// Jump flooding keeps, for each pixel, the nearest shape pixel found so far
// for two channels at once: xy for the first, zw for the second, -1 for none.
// Seeds are pixel positions held as 16-bit integers, half the traffic of
// floats on every pass; none is marked by the largest value.
constant ushort RSNoSeed = 0xffff;

kernel void RSJumpFloodSeed(texture2d<float, access::read> coverage [[texture(0)]],
                            texture2d<ushort, access::write> seeds [[texture(1)]],
                            constant RSDistanceUniforms &uniforms [[buffer(0)]],
                            uint2 pixel [[thread_position_in_grid]]) {
  if (pixel.x >= seeds.get_width() || pixel.y >= seeds.get_height()) return;
  float4 covered = coverage.read(pixel);
  ushort4 seed = ushort4(RSNoSeed);
  if (covered[uniforms.channels.x] >= 0.5) seed.xy = ushort2(pixel);
  if (covered[uniforms.channels.y] >= 0.5) seed.zw = ushort2(pixel);
  seeds.write(seed, pixel);
}

kernel void RSJumpFloodStep(texture2d<ushort, access::read> from [[texture(0)]],
                            texture2d<ushort, access::write> to [[texture(1)]],
                            constant int &jump [[buffer(0)]],
                            uint2 pixel [[thread_position_in_grid]]) {
  uint width = to.get_width(), height = to.get_height();
  if (pixel.x >= width || pixel.y >= height) return;
  float2 here = float2(pixel);
  ushort4 best = from.read(pixel);
  float first = best.x == RSNoSeed ? INFINITY : distance_squared(here, float2(best.xy));
  float second = best.z == RSNoSeed ? INFINITY : distance_squared(here, float2(best.zw));
  for (int dy = -1; dy <= 1; ++dy)
    for (int dx = -1; dx <= 1; ++dx) {
      int2 other = int2(pixel) + int2(dx, dy) * jump;
      if (other.x < 0 || other.y < 0 || other.x >= int(width) || other.y >= int(height)) continue;
      ushort4 seed = from.read(uint2(other));
      if (seed.x != RSNoSeed && distance_squared(here, float2(seed.xy)) < first) {
        first = distance_squared(here, float2(seed.xy));
        best.xy = seed.xy;
      }
      if (seed.z != RSNoSeed && distance_squared(here, float2(seed.zw)) < second) {
        second = distance_squared(here, float2(seed.zw));
        best.zw = seed.zw;
      }
    }
  to.write(best, pixel);
}

// A partly covered pixel sits about half a pixel less its coverage from the
// edge; an uncovered one half a pixel short of the nearest covered centre.
static float RSShapeDistance(ushort2 seed, float2 here, float covered, float reach) {
  if (covered > 0.0) return max(0.5 - covered, 0.0);
  return seed.x == RSNoSeed ? reach : min(distance(here, float2(seed)) - 0.5, reach);
}

// The value at the nearest shape pixel; a partly covered pixel is its own.
static float RSNearestValue(texture2d<float, access::read> values, ushort2 seed, uint2 here, float covered,
                            uint channel) {
  if (covered > 0.0) return values.read(here)[channel];
  return seed.x == RSNoSeed ? 0.0 : values.read(uint2(seed))[channel];
}

kernel void RSJumpFloodDistance(texture2d<ushort, access::read> seeds [[texture(0)]],
                                texture2d<float, access::read> coverage [[texture(1)]],
                                texture2d<float, access::read> values [[texture(2)]],
                                texture2d<float, access::write> field [[texture(3)]],
                                constant RSDistanceUniforms &uniforms [[buffer(0)]],
                                uint2 pixel [[thread_position_in_grid]]) {
  if (pixel.x >= field.get_width() || pixel.y >= field.get_height()) return;
  ushort4 seed = seeds.read(pixel);
  float4 covered = coverage.read(pixel);
  float2 here = float2(pixel);
  uint first = uniforms.channels.x, second = uniforms.channels.y;
  field.write(float4(RSShapeDistance(seed.xy, here, covered[first], uniforms.reach),
                     RSNearestValue(values, seed.xy, pixel, covered[first], first),
                     RSShapeDistance(seed.zw, here, covered[second], uniforms.reach),
                     RSNearestValue(values, seed.zw, pixel, covered[second], second)),
              pixel);
}

// Adds `source` times `weight` into `sum`, or replaces what `sum` held when
// `first`, so several renders of one picture average into it.
kernel void RSAccumulate(texture2d<float, access::read> source [[texture(0)]],
                         texture2d<float, access::read_write> sum [[texture(1)]],
                         constant float2 &settings [[buffer(0)]],
                         uint2 at [[thread_position_in_grid]]) {
  if (at.x >= sum.get_width() || at.y >= sum.get_height()) return;
  float4 added = source.read(at) * settings.x;
  sum.write(settings.y > 0.5 ? added : sum.read(at) + added, at);
}

// Counts into `count` the pixels where `a` and `b` differ in any channel by
// more than `threshold`.
kernel void RSCountDifferences(texture2d<float, access::read> a [[texture(0)]],
                               texture2d<float, access::read> b [[texture(1)]],
                               constant float &threshold [[buffer(0)]],
                               device atomic_uint *count [[buffer(1)]],
                               uint2 at [[thread_position_in_grid]]) {
  if (at.x >= a.get_width() || at.y >= a.get_height()) return;
  float4 apart = abs(a.read(at) - b.read(at));
  if (max(max(apart.x, apart.y), max(apart.z, apart.w)) > threshold)
    atomic_fetch_add_explicit(count, 1, memory_order_relaxed);
}
