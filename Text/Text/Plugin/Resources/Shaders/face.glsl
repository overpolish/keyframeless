// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Face"
// The type's fill: the clip's Color, accented words in the accent's colour
// and the word being said in its own when the look gives them one.

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec4 masks = textMasks(fragCoord);
  float said = iSaidApart ? masks.b : 0.0;
  float accent = iAccentApart ? max(masks.g - said, 0.0) : 0.0;
  float plain = max(masks.r - accent - said, 0.0);
  vec4 face = premultiplied(iTextColor) * plain + premultiplied(iAccentColor) * accent + premultiplied(iSaidColor) * said;
  fragColor = over(face, below(fragCoord));
}
