// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Extrude" symbol="cube"
// A solid block of depth behind the type, running from each glyph to the
// handle, shaded from Front next to the type to Back at its far end. Put it
// below the face.

// #color label="Front" default="#7b4dff"
uniform vec4 uFront;
// #color label="Back" default="#24124f"
uniform vec4 uBack;
// #point label="Depth" default="0.35,-0.45"
uniform vec2 uDepth;

// How deep word `w`'s block runs along `back`, which words coming on as they
// are said grow each from their own start (wordValue).
float wordDepth(int w, vec2 centre, vec2 back) {
  return max(dot(wordValue(uDepth, w) - centre, back), 0.0);
}

// The word of the glyph nearest `p`, `d` from its edge, read a pixel inside
// it against the distance's slope, since a point beside a glyph or at a
// corner of it may have none.
int wordNear(vec2 p, float d) {
  vec2 slope = vec2(textDistance(p + vec2(iPixel, 0.0)) - textDistance(p - vec2(iPixel, 0.0)),
                    textDistance(p + vec2(0.0, iPixel)) - textDistance(p - vec2(0.0, iPixel)));
  float size = length(slope);
  return textWord(size > 0.0 ? p - slope / size * (max(d, 0.0) + iPixel) : p);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 centre = iBox.xy + 0.5 * iBox.zw, reach = uDepth - centre;
  float full = length(reach);
  vec4 block = vec4(0.0);
  if (full > 0.0) {
    vec2 back = reach / full;
    float depth = 0.0, shallowest = ssFar;
    for (int w = 0; w < iWordCount; ++w) {
      float word = wordDepth(w, centre, back);
      depth = max(depth, word);
      shallowest = min(shallowest, word);
    }
    // Only words growing their own blocks need to know whose glyph a walk
    // meets; otherwise every block runs to the same depth.
    bool uneven = shallowest < depth;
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
    //
    // Each word's block runs only as deep as its own: the walk goes as deep
    // as the deepest, and a landing past its glyph's word's depth walks on
    // through the glyph to what lies behind it. The last pixel of a block's
    // end is smoothed, as a walk that falls short of a glyph smooths it. A
    // glyph's word is read a pixel further in where the distance and the
    // glyph's own pixels disagree at a corner; a glyph with none still has no
    // block.
    float along = 0.0, closest = ssFar, closestAlong = 0.0, before = 0.0, beforeD = ssFar, own = depth;
    float least = max(0.5 * iPixel, depth / 128.0);
    bool landed = false;
    int owner = -1;
    for (int i = 0; i < 160 && along <= depth; ++i) {
      float d = textDistance(fragCoord - back * along);
      if (d <= -0.5 * iPixel) {
        float landing = beforeD < ssFar ? mix(before, along, clamp(beforeD / (beforeD - d), 0.0, 1.0)) : along;
        int which = textWord(fragCoord - back * along);
        if (which < 0) which = wordNear(fragCoord - back * along, d);
        float word = !uneven ? depth : which < 0 ? 0.0 : wordDepth(which, centre, back);
        if (word > 0.0 && landing <= word + iPixel) {
          closest = max(d, landing - word - 0.5 * iPixel);
          closestAlong = landing;
          own = word;
          landed = true;
          owner = which;
          break;
        }
        closest = ssFar;
        before = along;
        beforeD = ssFar;
        along += max(-d, least);
        continue;
      }
      if (d < closest) {
        closest = d;
        closestAlong = along;
      }
      before = along;
      beforeD = d;
      along += max(d, least);
    }
    if (!landed && closest < 0.5 * iPixel) {
      owner = wordNear(fragCoord - back * closestAlong, closest);
      if (uneven) {
        own = owner < 0 ? 0.0 : wordDepth(owner, centre, back);
        closest = own > 0.0 ? max(closest, closestAlong - own - 0.5 * iPixel) : ssFar;
      }
    }
    vec2 hit = fragCoord - back * closestAlong;
    float shade = own > 0.0 ? clamp(closestAlong / own, 0.0, 1.0) : 0.0;
    block = premultiplied(mix(uFront, uBack, shade)) * edge(closest) * textNearOpacity(hit);
    // The block runs away from its glyph, often nearer another word's, so it
    // tells the smear whose it is.
    claimWord(owner, edge(closest));
  }
  fragColor = over(block, below(fragCoord));
}
