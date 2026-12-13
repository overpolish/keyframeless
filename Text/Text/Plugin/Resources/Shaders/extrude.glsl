// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Extrude"
// A solid block of depth behind the type, running from each glyph to the
// handle, shaded from Front next to the type to Back at its far end. Put it
// below the face.

// #color label="Front" default="#7b4dff"
uniform vec4 uFront;
// #color label="Back" default="#24124f"
uniform vec4 uBack;
// #point label="Depth" default="0.35,-0.45"
uniform vec2 uDepth;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 centre = iBox.xy + 0.5 * iBox.zw, reach = uDepth - centre;
  float depth = length(reach);
  vec4 block = vec4(0.0);
  if (depth > 0.0) {
    // Back along the depth towards the type, stepping by the distance to the
    // nearest glyph, so the walk lands on the glyph's edge however deep the
    // block is. The closest it comes gives the edge its smoothing, and how
    // far back it was gives the shade. Steps are at least a share of the
    // depth, so a walk grazing a glyph's side still reaches the block's end,
    // and the landing is placed between the last step outside the glyph and
    // the first inside, as the signed distance crosses 0, so the shade runs
    // smoothly instead of in steps. A walk lands only half a pixel inside: one
    // running along a glyph's side reads distances a hair either side of 0,
    // which would land it at random.
    vec2 back = reach / depth;
    float along = 0.0, closest = ssFar, closestAlong = 0.0, before = 0.0, beforeD = ssFar;
    float least = max(0.5 * iPixel, depth / 128.0);
    for (int i = 0; i < 160 && along <= depth; ++i) {
      float d = textDistance(fragCoord - back * along);
      if (d <= -0.5 * iPixel) {
        closest = d;
        closestAlong = beforeD < ssFar ? mix(before, along, clamp(beforeD / (beforeD - d), 0.0, 1.0)) : along;
        break;
      }
      if (d < closest) {
        closest = d;
        closestAlong = along;
      }
      before = along;
      beforeD = d;
      along += max(d, least);
    }
    vec2 hit = fragCoord - back * closestAlong;
    block = premultiplied(mix(uFront, uBack, closestAlong / depth)) * edge(closest) * textNearOpacity(hit);
  }
  fragColor = over(block, below(fragCoord));
}
