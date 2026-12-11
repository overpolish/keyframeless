# Text

An FxPlug generator that draws its own text, so titles and captions do not depend on Motion's text layers or on how a Motion title template is built. It appears in Motion under Library > Generators > Keyframeless as Text · KF.

## Parameters and controls

- **Text**: the string. Line breaks start new lines, and lines wrap to Width.
- **Font**: two pop-ups, the family and then its face (Regular, Bold, Italic and so on), each item drawn in its own face. The face is stored by PostScript name in a hidden Font Name parameter, which FCPXML can set; the host's font menu is not used because it crashes FCPXML import and export in FCP 13.0. A face not installed on the Mac stays named, marked missing, and draws in the system font.
- **Size**: the type size in pixels of the full-resolution frame, like Motion's own text, so a reduced-resolution preview shows the same picture. 100 by default.
- **Width**: the text box's width in pixels of the full-resolution frame, which lines wrap to and centre in. 0, the default, fits the box to the longest line and wraps only at the frame's width.
- **Color**: the fill, with alpha for opacity. White by default.
- **Position**: the text's centre as a point parameter, so it keyframes and undoes like any other.

In the viewer a box surrounds the text with a margin of 6 points on screen at any zoom, which keeps the glyphs inside it while the picture catches up with a zoom. Resting the pointer inside it turns the box's line Keyframeless orange and shows an open hand; dragging closes the hand and moves the text by writing Position. The box has a disc on each corner and a pill on its left and right sides, and the one under the pointer turns orange:

- Dragging a corner scales Size, and Width when it is set, keeping the opposite corner still.
- Dragging a side sets Width, so the lines reflow, keeping the opposite side still. With Width at 0 the drag starts from the box's fitted width.
- Holding Option during either keeps the box's centre still instead.

A drag writes only the parameters it changes, each in its own undo step per pointer movement. The host redraws the control only on pointer events, so its states change at once rather than animating.

## Layout

- `Text/Plugin/` is the XPC service PlugInKit registers. `Info.plist` declares the generator (`FxGenerator`) and its on-screen control (`FxOnScreenControl`) in the Keyframeless group.
  - `Core/TextPlugin.m` registers the parameters. `Core/TextState.m` reads them for one time, for the render and the on-screen control alike, and carries them to the render in the plugin state, because parameters cannot be read while rendering.
  - `Layout/TextStyle.m` holds the font, size and colour, and finds the installed face for a stored font name.
  - `Inspector/TextFontRow.m` binds [InspectorControls](../InspectorControls/README.md)' font row to Font Name through [PluginHost](../PluginHost/README.md): it refreshes on the inspector clock and writes a pick in one undo step.
  - `Layout/TextLayout.m` decides where the text sits: its box in the frame's own pixels and the Core Text frame drawn in it. The render and the on-screen control both use it, so the box always matches what is drawn.
  - `Render/TextRaster.m` draws the coverage of one output tile of that layout into a one-byte mask, bottom row first like FxPlug's textures. Every tile draws the same frame-wide layout, so tiles join without seams.
  - `Render/TextRenderer.m` works out the region of the tile the text can mark, draws it with `TextRaster`, and hands it to [RenderSupport](../RenderSupport/README.md)'s `RSDrawMask`, which fills it into the host's tile in the text's colour, in any pixel format.
  - `Render/TextShaders.metal` only includes RenderSupport's and OnScreenControls' shaders, so they compile into this plugin's default library.
  - `OSC/TextOSC.m` subclasses [OnScreenControls](../OnScreenControls/README.md)' `OSCControl`: it lists one box, the layout's box around the text, with corner and side handles, and writes the parameters a drag changes. Drawing, hit testing, hover, cursors and undo are the package's.
  - `OSC/TextDrag.m` works out the Size, Width and Position a drag of the body or a handle leads to, without the host.
- `Text/Wrapper Application/` holds the wrapper application's Info.plist and its one-line `main()`; everything else comes from the [WrapperApplication](../WrapperApplication/README.md) package.

Each folder is its own synchronized group in the Xcode project, bound to one target, so new files join the right target without exception lists. Host behaviour the code relies on is recorded in [docs/host](../docs/host/README.md).

## Tests

```sh
Text/Tests/run.sh
```

`LayoutTests.m` lays text out and draws it on the CPU with AddressSanitizer and UndefinedBehaviorSanitizer: the text is centred and sized from the frame, the first line sits at the top, tiles drawn one by one match the frame drawn whole, a half-resolution frame shows the text at half the size, empty text clears the tile, and the layout box encloses every drawn pixel wherever the text is placed, and a set Width is the box's width with the lines wrapped inside it. `DragTests.m` checks the drags: the body moves the text, a corner scales about the opposite corner and only along its diagonal, Option scales about the centre with a set Width scaling too, sides set Width keeping the opposite side, and every drag stays within the parameters' ranges. `FontRowTests.m` checks the Font row against a host double: it shows the stored face, writes a pick once in one host action and one undo step named Change Font, and goes back to the stored face when the host refuses the write. The control's drawing and pointer handling are tested in OnScreenControls; how they behave in the host is checked there.

## Checking it in Motion

Build the **Text** scheme, register the build with `pluginkit -a` (see the [root README](../README.md#build-and-test)), relaunch Motion, and add Text · KF from Library > Generators > Keyframeless.

1. "Text" reads upright in white in the middle of the canvas, with a square-cornered white box a few points outside it, discs on its corners and pills on its left and right sides.
2. Hovering inside the box turns it orange and shows an open hand; dragging moves the text and the box together, and Edit > Undo puts it back.
3. With Position keyframed, dragging at another time sets a keyframe there.
4. Editing the Text field, including a line break, resizes the box to the new text.
5. The Font row lines up with the rows around it. Picking a family keeps the weight and slant where the family has them; picking a face redraws the text and its box, and Edit > Undo goes back.
6. Dragging Size scales the text and box together, and Size keyframes.
7. Picking a colour changes the text's fill and matches a Motion rectangle given the same colour, including in a wide-gamut HDR project. Lowering the colour's opacity fades the text without darkening its edges, and Color keyframes.
8. Dragging a corner scales the text with the opposite corner still and a diagonal resize cursor; with Option it scales about the centre. Dragging a side pill reflows the lines and sets Width, with the opposite side still. Edit > Undo steps back through the drag, and on a rotated layer the cursors point along the turned box.
9. Zooming the canvas, lowering the render resolution, or moving and rotating the layer with Motion's own transform keeps the box on the text, and the text keeps its size relative to the frame.
