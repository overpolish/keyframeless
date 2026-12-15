// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Write On" symbol="signature"
// The text written in as the clip starts: a soft pen edge travels along each
// line in reading order, top line first, revealing what the layers below drew,
// and the gaps between words become the pauses between them, the edge
// blurring as it travels. Whole once
// written, and from the start on a still or with Animate In off. It goes in
// front of the layers it reveals.

// #float label="Write Time" min=0.2 max=10 default=1.8 intro
uniform float uWriteTime;
// #float label="Pen Edge" min=0 max=2 default=0.4
uniform float uEdge;

// How far along the text p lies, in frame pixels, reading the lines in order:
// the widths of the lines above it and then how far into its own it is. A
// point between lines belongs to the nearer one.
float alongText(vec2 p) {
  float before = 0.0, along = 0.0, nearest = 1e9;
  for (int i = 0; i < iLineCount; ++i) {
    vec4 line = iLine(i);
    if (line.z <= 0.0) continue;
    float apart = max(max(line.y - p.y, p.y - (line.y + line.w)), 0.0);
    if (apart < nearest) {
      nearest = apart;
      along = before + clamp(p.x - line.x, 0.0, line.z);
    }
    before += line.z;
  }
  return along;
}

float textLength() {
  float total = 0.0;
  for (int i = 0; i < iLineCount; ++i) total += max(iLine(i).z, 0.0);
  return total;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec4 under = below(fragCoord);
  // A still, or a clip with Animate In off, shows the text written.
  if (iInEnd < -1000.0 || uWriteTime <= 0.0) {
    fragColor = under;
    return;
  }
  float edge = max(uEdge * iEm, 1.0), total = textLength() + edge, along = alongText(wholeRest(fragCoord));
  // The edge moves at a steady pace, so what shows while the shutter is open
  // is the average of a ramp sliding along.
  float opened = clamp((iTime - iExposure) / uWriteTime, 0.0, 1.0) * total;
  float closed = clamp(iTime / uWriteTime, 0.0, 1.0) * total;
  fragColor = under * rampAverage((opened - along) / edge, (closed - along) / edge);
}
