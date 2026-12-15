// SPDX-FileCopyrightText: 2026 overpolish
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// #title "Face" symbol="textformat"
// The type's fill: the clip's Color, accented words in the accent's colour
// and the word being said in its own when the look gives them one. Said
// Arrive is how far the said word has taken its colour from the word before,
// which hands it back as it goes; a Word by Word track moves it from 0 to 1
// as each word is said.

// #float label="Said Arrive" min=0 max=1 default=1
uniform float uArrive;

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec4 masks = textMasks(fragCoord);
  float arrive = clamp(saidValue(uArrive), 0.0, 1.0);
  float said = iSaidApart ? masks.b * arrive + masks.a * (1.0 - arrive) : 0.0;
  float accent = iAccentApart ? max(masks.g - said, 0.0) : 0.0;
  float plain = max(masks.r - accent - said, 0.0);
  vec4 face = premultiplied(iTextColor) * plain + premultiplied(iAccentColor) * accent + premultiplied(iSaidColor) * said;
  fragColor = over(face, below(fragCoord));
}
