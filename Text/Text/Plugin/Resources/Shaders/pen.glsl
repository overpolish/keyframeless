// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Pen" symbol="pencil.tip"
// The layers below written on as the clip starts, along the strokes a pen
// takes through each letter, in reading order at a steady pace, with a round
// tip. Any font writes: one with a stroke font, such as EMS Allure, follows
// its strokes; any other is written along the middle of its letters, and the
// writing blurs as the pen moves. Written whole on a still or with Animate In
// off. It goes in front of the layers it writes.

// #float label="Write Time" min=0.2 max=10 default=2.4 intro
uniform float uWriteTime;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec4 under = below(fragCoord);
  // A still, or a clip with Animate In off, shows the text written; where
  // nothing is drawn below there is nothing to write.
  if (iInEnd < -1000.0 || uWriteTime <= 0.0 || under.a <= 0.0) {
    fragColor = under;
    return;
  }
  fragColor = under * strokeWrittenOver(fragCoord, (iTime - iExposure) / uWriteTime, iTime / uWriteTime);
}
