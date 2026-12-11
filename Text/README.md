# Text

An FxPlug generator that draws its own text, so titles and captions do not depend on Motion's text layers or on how a Motion title template is built. It appears in Motion under Library > Generators > Keyframeless as Text · KF.

## Parameters and controls

- **Text**: the string, drawn in white in the system font at a tenth of the frame height, so a reduced-resolution preview shows the same picture. Line breaks start new lines, and lines wider than the frame wrap.
- **Position**: the text's centre as a point parameter, so it keyframes and undoes like any other.

In the viewer a box surrounds the text with a margin of 6 points on screen at any zoom, which keeps the glyphs inside it while the picture catches up with a zoom. Resting the pointer inside it shows an open hand and grows a white band outside the box's line from 3 to 8 points over 160 ms, fading in as it starts; moving off the box runs the band back out the same way, from wherever it had got to. The host only redraws the control on pointer events, so the band moves while the pointer does and finishes on the next movement if the pointer stops early; leaving the viewer altogether removes it at once. Dragging keeps the band, closes the hand and moves the text by writing Position.

## Layout

- `Text/Plugin/` is the XPC service PlugInKit registers. `Info.plist` declares the generator (`FxGenerator`) and its on-screen control (`FxOnScreenControl`) in the Keyframeless group.
  - `Core/TextPlugin.m` registers the parameters and carries their values to the render in the plugin state, because parameters cannot be read while rendering.
  - `Layout/TextLayout.m` decides where the text sits: its box in the frame's own pixels and the Core Text frame drawn in it. The render and the on-screen control both use it, so the box always matches what is drawn.
  - `Render/TextRaster.m` draws one output tile of that layout into an RGBA8 buffer, bottom row first like FxPlug's textures. Every tile draws the same frame-wide layout, so tiles join without seams.
  - `Render/TextRenderer.m` uploads the buffer and copies it into the host's tile with `TextShaders.metal`, which works for any output pixel format. `Render/TextMetal.m` keeps the command queue, shader library and pipelines per GPU for both the render and the control.
  - `OSC/TextOSC.m` is the on-screen control: the box styled for its state and drawn by one distance-field shader, hit testing, hover, and drags, which become Position writes with one undo group per drag tick. `OSC/TextOSC+Geometry.m` holds the host geometry it builds on: frame and canvas conversions, the parameters, and the padded box from the layout.
- `Text/Wrapper Application/` holds the wrapper application's Info.plist and its one-line `main()`; everything else comes from the [WrapperApplication](../WrapperApplication/README.md) package.

Each folder is its own synchronized group in the Xcode project, bound to one target, so new files join the right target without exception lists. Host behaviour the code relies on is recorded in [docs/host](../docs/host/README.md).

## Tests

```sh
Text/Tests/run.sh
Text/Tests/run-shader.sh
```

`run.sh` lays text out and draws it on the CPU with AddressSanitizer and UndefinedBehaviorSanitizer: the text is centred and sized from the frame, the first line sits at the top, tiles drawn one by one match the frame drawn whole, a half-resolution frame shows the text at half the size, empty text clears the tile, and the layout box encloses every drawn pixel wherever the text is placed. It also steps the hover band's timing: it eases in and out over its duration, and turning around partway continues from where it had got to.

`run-shader.sh` compiles the plugin's shaders and draws the on-screen control's outline on the GPU: the dark edge and the hover band are each one band, no darker at the corners than along the sides; the line runs unbroken through the corners; the hover band reaches outwards only; and anti-aliased edges keep their colour with the coverage in alpha, because the host composites the control as straight alpha. The control's pointer handling needs the host and is checked there.

## Checking it in Motion

Build the **Text** scheme, register the build with `pluginkit -a` (see the [root README](../README.md#build-and-test)), relaunch Motion, and add Text · KF from Library > Generators > Keyframeless.

1. "Text" reads upright in white in the middle of the canvas, with a white box a few points outside it.
2. Hovering inside the box turns it orange and shows an open hand; dragging moves the text and the box together, and Edit > Undo puts it back.
3. With Position keyframed, dragging at another time sets a keyframe there.
4. Editing the Text field, including a line break, resizes the box to the new text.
5. Zooming the canvas, lowering the render resolution, or moving and rotating the layer with Motion's own transform keeps the box on the text.
