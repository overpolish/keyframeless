# Writing a Text style

## What a style is

Text draws a title in Final Cut Pro. A style sets its font and colour and its look: a stack of layers drawn back to front, how the words move on and off, how they follow speech, and how moving words are motion blurred.

Every layer is a GLSL fragment shader in Shadertoy's form:

```glsl
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  fragColor = below(fragCoord);
}
```

A layer receives what the layers behind it drew through `below(p)` and replaces it with `fragColor`. The first layer in the list is the furthest back. The `face` layer draws the glyphs themselves; a style with no face layer shows no type unless another layer draws it from `textMasks(p)`.

The layers draw over nothing, and what they leave is laid over the picture under the title, the footage in Final Cut Pro. `backdrop(p)` reads that picture at any point, premultiplied and in linear light, so a layer can bend, blur, tint or frost the footage seen through the type: for glass, sample `backdrop` at an offset inside the letters and draw the result there. Do not copy the footage into `fragColor` outside the type, as it is already there; and `below(p)` never holds it. Previews show a sample picture in its place.

## Space, colour and size

- `fragCoord` and every position the host gives are in frame pixels at full resolution, y up from the frame's bottom-left corner, whatever resolution Final Cut Pro renders at.
- Colours are premultiplied RGBA: `below(p)` returns premultiplied colour and `fragColor` must be premultiplied. `premultiplied(c)` turns a straight-alpha colour, such as a `#color` control, into premultiplied, and `over(top, under)` composites two premultiplied colours.
- `iEm` is the type size in frame pixels. Give lengths in ems and multiply by `iEm`, so a style keeps its proportions at any Size; the bundled shaders do.
- A layer runs only over the part of the frame within reach of the text, its padded box and the points it declares. A layer that draws across the whole frame says so with a `// #wholeframe` line.
- `iTime` is seconds into the clip. A layer whose drawing moves with time blurs its own motion from `iExposure`; see the helpers below.

## Controls

A control is a directive comment above the uniform it feeds; the Creator shows it as a slider, switch, colour well or on-screen handle:

```glsl
// #title "Extrude"
// #float label="Depth" min=0 max=1 default=0.3
uniform float uDepth;
// #color label="Side Color" default="#203040"
uniform vec4 uSide;
// #point label="Light" default="0,-2"
uniform vec2 uLight;
```

- `#float`, `#int` and `#bool` feed a `float`, `int` and `bool` uniform; `#color` feeds a `vec3` or `vec4` (straight alpha), default `"#rrggbb"` or `"#rrggbbaa"`; `#point` feeds a `vec2`, given in ems from the text box's centre with `default="x,y"` and arriving in the shader in frame pixels, with a handle the user drags on the picture.
- `label`, `min`, `max` and `default` are the attributes; only blank lines may come between a directive and its uniform.
- On a `#float`, the bare flag `pads` says the value is how far, in ems, the layer draws past the text's box, so the box on the picture takes it in; `intro` says the value is how many seconds the layer takes to play in, so previews play at least that long.
- `// #title "Name" symbol="sparkles"` names the layer in the Creator and, with an SF Symbol, gives it its tab in the Style panel; the Creator's editor completes symbols that suit a layer after `symbol="`, and any symbol macOS knows works.

## Rules

- Write one `mainImage`; helper functions and constants are fine. Do not write `#version`, `precision` or declarations of the host's inputs: they are already there.
- Do not name anything `out`, `in`, `inout`, `half`, `input`, `output`, `filter` or `sample`; they are reserved.
- Read the layers behind with `below(p)`, the footage with `backdrop(p)`, the glyphs with `textMasks(p)` and the distance fields with the helpers below, never with `texture` on the host's own textures.
- On big type the distances are measured at a fraction of the frame's pixels, about 160 to the em, and read back smoothly. A shader that takes the slope of `textDistance` by sampling it a little apart should sample at least `0.015 * iEm` apart, so the steps between measured pixels do not show in the slope.
- The text's box (`iBox`), each line's (`iLine(i)`) and each word's span what the letters reach rather than the font's line height: from cap height down to the baseline, out to descenders and accents on lines that have them. Capitals sit centred in them in any font, so a background drawn around a box with even padding looks even.
- `textDistance(p)` is a signed distance in frame pixels: positive outside the type, negative inside it (down to half an em in), smooth across the edge. Its slope points out of the letter, so a bevel or a dome can be shaped from it: `clamp(-textDistance(p) / bevel, 0.0, 1.0)` runs from 0 at the edge to 1 a bevel's width in.
- Keep a bundled shader by name where it does the job, giving only the values that differ from its defaults.

## The style as text

A style travels as plain text: its JSON after a `// #look` line, then each shader of its own after a `// #shader <name>` line, which a layer names in its `"source"`:

```
// #look
{
  "font": "Anton-Regular", "textColor": "#ffffff", "alignment": "centre", "anchor": "middle",
  "lineSpacing": 0, "tracking": 0, "allCaps": true,
  "layers": [
    {"shader": "shadow", "values": {"uDistance": 0.08}},
    {"source": "extrude", "values": {"uDepth": 0.35}},
    {"shader": "face"}
  ],
  "motion": {"in": {"whole": [], "word": [{"property": "opacity", "keyframes": [{"atMs": 0, "value": 0}, {"atMs": 200, "value": 1}]}]},
             "out": {"whole": [{"property": "opacity", "keyframes": [{"atMs": 0, "value": 1}, {"atMs": 150, "value": 0}]}], "word": []}},
  "motionBlur": "smear"
}
// #shader extrude
// #title "Extrude"
// #float label="Depth" min=0 max=1 default=0.3
uniform float uDepth;
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  ...
}
```

The JSON's fields:

- `font`: a PostScript font name. `textColor`: `"#rrggbb"`. `alignment`: `"left"`, `"centre"` or `"right"`. `anchor`: `"top"`, `"middle"` or `"bottom"`. `lineSpacing`: ems. `tracking`: a percentage of the type size. `allCaps`: true or false.
- `accent`: `{"font": ..., "scale": 1.3, "color": "#ffd60a"}`, the face the words a user marks take; leave it out for none.
- `arrangement`: `"lines"`, `"stack"` (a couple of words a line, each accented run on its own) or `"staircase"`, with `step` in ems.
- `words`: `{"reveal": true}` brings each word on as it is said, `"visible": 3` keeps only that many showing, `"color"` colours the word being said.
- `layers`: back to front. `{"shader": "<name>"}` for a bundled shader, `{"source": "<section>"}` for one of the style's own, each with `"values"` by uniform name and optionally `"expose"`, the uniform names of the controls the clip's Style panel offers on the layer's tab, and `"symbol"`, an SF Symbol for that tab in place of the shader's: a number, `true`/`false`, `"#rrggbb"` or `[x, y]`. A layer's `"motion"` moves its controls with the text: `{"in": [TRACK], "words": [TRACK], "hold": [TRACK], "out": [TRACK]}`, each TRACK naming a control as `"value": "<uniform>"` with keyframes in `in`, `words` and `out` or a wave in `hold`, as below. Each word plays the layer's `words` tracks from when it is said, and a shader reads a control's value at a word with `wordValue(uControl, word)`, or at the word being said with `saidValue(uControl)`; with no `words` tracks a layer replays its `in` tracks on each word while words come on as they are said. A mark on the said word moves by a control its `words` track takes from 0 to 1, as the bundled underline, pill and word glow do with `uArrive`, and the face with its said colour: `"words": [{"value": "uArrive", "keyframes": [{"atMs": 0, "value": 0}, {"atMs": 300, "value": 1, "easing": "ease-out"}]}]`. Its values are factors on the control's setting, so the user's setting stays the target: 0 to 1 grows a number from nothing to its setting, brings a point from the text box's centre out to its handle, or fades a colour in; ints and switches do not move. For example Extrude's depth growing as the type lands and breathing while it holds: `"motion": {"in": [{"value": "uDepth", "keyframes": [{"atMs": 60, "value": 0}, {"atMs": 420, "value": 1, "easing": "back-out"}]}], "hold": [{"value": "uDepth", "wave": {"shape": "sine", "amplitude": 0.1, "periodMs": 2400}}]}`.
- `motion`: `in` plays from the clip's start, `out` ends at its end and `hold` keeps the text moving in between. Each has `whole` tracks, moving the text as one, `word` tracks, moving each word in turn, and optionally `character`: `{"cycle": [[TRACK], [TRACK]], "spreadMs": 300, "order": "forward"}`, the characters taking the cycle's sets of tracks in turn and starting again after the last, each starting up to `spreadMs` after the first in that order (`forward`, `backward`, `middle` or `random`). For example four sets moving `offsetX` from -0.6, `offsetY` from -0.6, `offsetX` from 0.6 and `offsetY` from 0.6 bring 'WORD' in from all four sides. `words` is the Word by Word animation, `{"word": [TRACK], "character": ...}` without `whole`, which each word and its characters play as it is said when `words.reveal` is on, in place of `in`, for example a pop per word where `in` grows the whole text; a style with no `words` tracks in its motion plays `in` on each word instead. A word stays hidden until it is said, and finishes what it plays as it is said by the time the next word is said, sped up where that comes sooner than the animation's length, resting before the next word, where characters are spread, for one of the next word's character steps, at most half the gap; a word that fits, as the last does, plays at its own pace. A track in `in` or `out` is `{"property": ..., "keyframes": [...]}` with property `opacity`, `scale`, `offsetX` and `offsetY` (ems, positive across and down), `rotate` (degrees, clockwise), `rotateX` or `rotateY` (degrees, turning a word like a card); a keyframe is `{"atMs": 0, "value": 0, "easing": "ease-out"}` with easing `linear`, `ease-in`, `ease-out`, `ease-in-out` or `back-out` (and `"overshoot"` for back-out), at most 2 seconds in. A track in `hold` is `{"property": ..., "wave": {"shape": "sine", "amplitude": 2, "periodMs": 1600, "staggerMs": 120}}`: `sine` and `triangle` swing between minus and plus the amplitude once a period, `noise` wanders smoothly about once a period and differently for each word, and `staggerMs` sets each word that much behind the one before. Waves of opacity and scale swing about 1 (an amplitude of 0.05 is 5%), those of offsets and turns about 0 in their own units. The hold eases in over 0.4 seconds once `in` is over and out before `out` starts, so it never fights the entrance or the exit. A wobble is a word `rotate` noise of a degree or two; a float a whole `offsetY` sine of a few hundredths of an em.
- `motionBlur`: `"smear"` smears one render along the way each word moves, which suits sliding, rising, scaling and flipping words and costs about a frame; `"blend"` averages whole renders across the frame's exposure, right for anything but many times the cost; `"off"` keeps every frame sharp.
