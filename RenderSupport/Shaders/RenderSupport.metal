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

// The sRGB curve each way, for colour taken out of its coverage.
static float3 RSEncodeSRGB(float3 linear) {
  return select(1.055 * pow(linear, float3(1.0 / 2.4)) - 0.055, linear * 12.92, linear <= 0.0031308);
}

static float3 RSDecodeSRGB(float3 encoded) {
  return select(pow((encoded + 0.055) / 1.055, float3(2.4)), encoded / 12.92, encoded <= 0.04045);
}

// `top`, premultiplied linear, over `under`, as the destination holds it.
fragment float4 RSOverFragment(RSVertexOut in [[stage_in]], texture2d<float, access::read> top [[texture(0)]],
                               texture2d<float, access::read> under [[texture(1)]]) {
  uint2 at = uint2(in.position.xy);
  float4 over = top.read(at);
  return over + under.read(at) * (1.0 - over.a);
}

// The host's premultiplied sRGB image in premultiplied linear light, for
// shaders that sample it.
fragment float4 RSDecodeSRGBFragment(RSVertexOut in [[stage_in]], texture2d<float, access::read> source [[texture(0)]]) {
  float4 encoded = source.read(uint2(in.position.xy));
  float alpha = saturate(encoded.a);
  return float4(alpha > 0.0 ? RSDecodeSRGB(saturate(encoded.rgb / alpha)) * alpha : float3(0.0), alpha);
}

// The same with `under` and the result premultiplied sRGB, as an 8-bit host
// buffer holds them: `under` is decoded to linear, `top` laid over it there,
// and the result encoded again.
fragment float4 RSOverSRGBFragment(RSVertexOut in [[stage_in]], texture2d<float, access::read> top [[texture(0)]],
                                   texture2d<float, access::read> under [[texture(1)]]) {
  uint2 at = uint2(in.position.xy);
  float4 below = under.read(at), over = top.read(at);
  float belowAlpha = saturate(below.a);
  float3 belowLinear = belowAlpha > 0.0 ? RSDecodeSRGB(saturate(below.rgb / belowAlpha)) * belowAlpha : float3(0.0);
  float4 mixed = over + float4(belowLinear, belowAlpha) * (1.0 - over.a);
  float alpha = saturate(mixed.a);
  float3 linear = alpha > 0.0 ? saturate(mixed.rgb / alpha) : float3(0.0);
  return float4(RSEncodeSRGB(linear) * alpha, alpha);
}

// Matches RSDistanceUniforms in RSPasses.m.
struct RSDistanceUniforms {
  uint2 channels;
  float reach;
  // 1 measures inside the shape: what is not covered becomes the shape.
  uint inverted;
};

static float4 RSCoverage(float4 covered, constant RSDistanceUniforms &uniforms) {
  return uniforms.inverted ? 1.0 - covered : covered;
}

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
  float4 covered = RSCoverage(coverage.read(pixel), uniforms);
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
// edge. An uncovered one measures to the nearest pixel at least half covered,
// whose edge lies past its centre by its coverage less half a pixel, so a
// shape's edge keeps its place within a pixel, which shows when a field is
// measured at a fraction of the picture's resolution.
static float RSShapeDistance(ushort2 seed, float2 here, float covered, float seedCovered, float reach) {
  if (covered > 0.0) return max(0.5 - covered, 0.0);
  return seed.x == RSNoSeed ? reach : min(distance(here, float2(seed)) + 0.5 - seedCovered, reach);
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
  float4 covered = RSCoverage(coverage.read(pixel), uniforms);
  float2 here = float2(pixel);
  uint first = uniforms.channels.x, second = uniforms.channels.y;
  float firstSeed = seed.x == RSNoSeed ? 1.0 : RSCoverage(coverage.read(uint2(seed.xy)), uniforms)[first];
  float secondSeed = seed.z == RSNoSeed ? 1.0 : RSCoverage(coverage.read(uint2(seed.zw)), uniforms)[second];
  field.write(float4(RSShapeDistance(seed.xy, here, covered[first], min(firstSeed, 1.0), uniforms.reach),
                     RSNearestValue(values, seed.xy, pixel, covered[first], first),
                     RSShapeDistance(seed.zw, here, covered[second], min(secondSeed, 1.0), uniforms.reach),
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

struct RSDownsampleSettings {
  int2 origin;
  uint factor;
  uint mode;
};

// Each destination pixel gathers the factor-by-factor block of source pixels
// from `origin` plus its own place times the factor, reading nothing past the
// source's edges: their average (mode 0), their largest value in each channel
// (mode 1) or the block's centre pixel (mode 2).
kernel void RSDownsample(texture2d<float, access::read> source [[texture(0)]],
                         texture2d<float, access::write> destination [[texture(1)]],
                         constant RSDownsampleSettings &settings [[buffer(0)]],
                         uint2 at [[thread_position_in_grid]]) {
  if (at.x >= destination.get_width() || at.y >= destination.get_height()) return;
  int factor = int(settings.factor);
  int2 first = settings.origin + int2(at) * factor, size = int2(source.get_width(), source.get_height());
  float4 result = 0.0;
  if (settings.mode == 2) {
    int2 centre = first + factor / 2;
    if (all(centre >= 0) && all(centre < size)) result = source.read(uint2(centre));
  } else {
    for (int y = 0; y < factor; ++y)
      for (int x = 0; x < factor; ++x) {
        int2 place = first + int2(x, y);
        float4 value = all(place >= 0) && all(place < size) ? source.read(uint2(place)) : float4(0.0);
        result = settings.mode == 1 ? max(result, value) : result + value;
      }
    if (settings.mode == 0) result /= float(factor * factor);
  }
  destination.write(result, at);
}

struct RSSmearSettings {
  float2 pixel;
  float2 origin;
  float4 ownerFrame;
  float4 ownerMap;
  float4 ownerShift;
  uint motions;
  uint claimed;
  uint claimShift;
};

// The motion for source pixel position `pixel` at `place`: the one `owners`
// names, 0 outside it, or past a pixel of the owners from their shape the
// one `claims` names there, where one does; 0 past the motions.
static uint RSSmearOwner(texture2d<float> owners, texture2d<float> claims, sampler nearest, float2 place, float2 pixel,
                         constant RSSmearSettings &settings) {
  float4 m = settings.ownerMap;
  float2 owned = float2(m.x * place.x + m.z * place.y, m.y * place.x + m.w * place.y) + settings.ownerShift.xy;
  float2 uv = (owned - settings.ownerFrame.xy) / settings.ownerFrame.zw;
  uint owner = 0;
  bool apart = true;
  if (all(uv >= 0.0) && all(uv <= 1.0)) {
    float4 nearestOwner = owners.sample(nearest, uv);
    owner = uint(nearestOwner.g * 255.0 + 0.5);
    apart = nearestOwner.r > 1.0;
  }
  if (settings.claimed && apart) {
    float2 last = float2(claims.get_width(), claims.get_height()) - 1.0;
    uint claim = uint(claims.read(uint2(clamp(floor(pixel), 0.0, last))).r * 255.0 + 0.5);
    if (claim) owner = claim + settings.claimShift;
  }
  return owner < settings.motions ? owner : 0;
}

// Averages `source` along how its content moved: each pixel follows the motion
// `owners` names in green, as (index) / 255 where its place falls in
// `ownerFrame`, else motion 0, or the one `claims` names in red the same way,
// `claimShift` further on, where it names one and the owners put the pixel
// apart from their shape. Motions are two float4 each, an affine map
// (a, b, c, d) and (tx, ty) from where content is at the end to where it was
// at the start, in the space `pixel` and `origin` place pixels in. A pixel
// that content crossed takes it for the share of the time it was there, so
// the average runs from the pixel towards where its content ended up, taking
// only what the same motion owns: content moving another way is not what
// passed over it.
kernel void RSSmear(texture2d<float> source [[texture(0)]],
                    texture2d<float> owners [[texture(1)]],
                    texture2d<float, access::write> destination [[texture(2)]],
                    texture2d<float> claims [[texture(3)]],
                    constant RSSmearSettings &settings [[buffer(0)]],
                    constant float4 *motions [[buffer(1)]],
                    uint2 at [[thread_position_in_grid]]) {
  if (at.x >= destination.get_width() || at.y >= destination.get_height()) return;
  constexpr sampler nearest(coord::normalized, filter::nearest, address::clamp_to_edge);
  constexpr sampler linear(coord::normalized, filter::linear, address::clamp_to_zero);
  float2 place = (float2(at) + 0.5) * settings.pixel + settings.origin;
  uint owner = RSSmearOwner(owners, claims, nearest, place, float2(at) + 0.5, settings);
  float4 map = motions[2 * owner], shift = motions[2 * owner + 1];
  float2 start = float2(map.x * place.x + map.z * place.y + shift.x, map.y * place.x + map.w * place.y + shift.y);
  float2 travel = (place - start) / settings.pixel;
  uint steps = uint(clamp(ceil(length(travel)) + 1.0, 1.0, 256.0));
  float2 size = float2(source.get_width(), source.get_height());
  float4 sum = 0.0;
  for (uint k = 0; k < steps; ++k) {
    float along = steps > 1 ? (float(k) + 0.5) / float(steps) : 0.0;
    float2 there = float2(at) + 0.5 + along * travel;
    if (k == 0 || RSSmearOwner(owners, claims, nearest, there * settings.pixel + settings.origin, there, settings) == owner)
      sum += source.sample(linear, there / size);
  }
  destination.write(sum / float(steps), at);
}
