# Text

An FxPlug generator that draws its own text, so titles and captions do not depend on Motion's text layers or on how a Motion title template is built. It appears in Motion under Library > Generators > Keyframeless as Text · KF.

## Parameters and controls

- **Text**: the string. Line breaks start new lines, and lines wider than the frame wrap.
- **Font**: the host's font menu. A font not installed on the Mac falls back to the system font.
- **Size**: the type size in pixels of the full-resolution frame, like Motion's own text, so a reduced-resolution preview shows the same picture. 100 by default.
- **Color**: the fill, with alpha for opacity. White by default.
- **Position**: the text's centre as a point parameter, so it keyframes and undoes like any other.

In the viewer a box with slightly rounded corners surrounds the text with a margin of 6 points on screen at any zoom, which keeps the glyphs inside it while the picture catches up with a zoom. Resting the pointer inside it turns the box's line Keyframeless orange and shows an open hand; dragging keeps the orange, closes the hand and moves the text by writing Position. The host redraws the control only on pointer events, so its states change at once rather than animating.

## Layout

- `Text/Plugin/` is the XPC service PlugInKit registers. `Info.plist` declares the generator (`FxGenerator`) and its on-screen control (`FxOnScreenControl`) in the Keyframeless group.
  - `Core/TextPlugin.m` registers the parameters. `Core/TextState.m` reads them for one time, for the render and the on-screen control alike, and carries them to the render in the plugin state, because parameters cannot be read while rendering.
  - `Layout/TextStyle.m` holds the font and size and finds the installed face for the font menu's value.
  - `Layout/TextLayout.m` decides where the text sits: its box in the frame's own pixels and the Core Text frame drawn in it. The render and the on-screen control both use it, so the box always matches what is drawn.
  - `Render/TextRaster.m` draws the coverage of one output tile of that layout into a one-byte mask, bottom row first like FxPlug's textures. Every tile draws the same frame-wide layout, so tiles join without seams.
  - `Render/TextRenderer.m` works out the region of the tile the text can mark, draws it with `TextRaster`, and hands it to [RenderSupport](../RenderSupport/README.md)'s `RSDrawMask`, which fills it into the host's tile in the text's colour, in any pixel format.
  - `Render/TextShaders.metal` only includes RenderSupport's and OnScreenControls' shaders, so they compile into this plugin's default library.
  - `OSC/TextOSC.m` subclasses [OnScreenControls](../OnScreenControls/README.md)' `OSCControl`: it lists one box, the layout's box around the text, and turns a drag of it into Position writes. Drawing, hit testing, hover, cursors and undo are the package's.
- `Text/Wrapper Application/` holds the wrapper application's Info.plist and its one-line `main()`; everything else comes from the [WrapperApplication](../WrapperApplication/README.md) package.

Each folder is its own synchronized group in the Xcode project, bound to one target, so new files join the right target without exception lists. Host behaviour the code relies on is recorded in [docs/host](../docs/host/README.md).

## Tests

```sh
Text/Tests/run.sh
```

Lays text out and draws it on the CPU with AddressSanitizer and UndefinedBehaviorSanitizer: the text is centred and sized from the frame, the first line sits at the top, tiles drawn one by one match the frame drawn whole, a half-resolution frame shows the text at half the size, empty text clears the tile, and the layout box encloses every drawn pixel wherever the text is placed. The control's drawing and pointer handling are tested in OnScreenControls; how they behave in the host is checked there.

## Checking it in Motion

Build the **Text** scheme, register the build with `pluginkit -a` (see the [root README](../README.md#build-and-test)), relaunch Motion, and add Text · KF from Library > Generators > Keyframeless.

1. "Text" reads upright in white in the middle of the canvas, with a white box a few points outside it.
2. Hovering inside the box turns it orange and shows an open hand; dragging moves the text and the box together, and Edit > Undo puts it back.
3. With Position keyframed, dragging at another time sets a keyframe there.
4. Editing the Text field, including a line break, resizes the box to the new text.
5. Picking another font in the Font menu, including a bold or italic face, redraws the text in it and the box fits the new shapes. Dragging Size scales the text and box together, and Size keyframes.
6. Picking a colour changes the text's fill and matches a Motion rectangle given the same colour, including in a wide-gamut HDR project. Lowering the colour's opacity fades the text without darkening its edges, and Color keyframes.
7. Zooming the canvas, lowering the render resolution, or moving and rotating the layer with Motion's own transform keeps the box on the text, and the text keeps its size relative to the frame.
