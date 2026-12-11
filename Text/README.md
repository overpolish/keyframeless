# Text

An FxPlug generator that draws its own text, so titles and captions do not depend on Motion's text layers or on how a Motion title template is built. It appears in Motion under Library > Generators > Keyframeless as Text · KF.

It has one parameter, Text, and draws it in white in the system font, centred in the frame, with the type a tenth of the frame height so a reduced-resolution preview shows the same picture. Line breaks in the parameter start new lines.

## Layout

- `Text/Plugin/` is the XPC service PlugInKit registers. `Info.plist` declares it to the hosts as an `FxGenerator` in the Keyframeless group.
  - `Core/TextPlugin.m` registers the parameters and carries the string to the render in the plugin state, because parameters cannot be read while rendering.
  - `Render/TextRaster.m` lays the text out with Core Text and draws one output tile of it into an RGBA8 buffer. Every tile draws the same frame-wide layout, so tiles join without seams.
  - `Render/TextRenderer.m` uploads that buffer and copies it into the host's tile with `TextShaders.metal`, which works for any output pixel format. The command queue, shader library and pipelines are kept per GPU.
- `Text/Wrapper Application/` holds the wrapper application's Info.plist and its one-line `main()`; everything else comes from the [WrapperApplication](../WrapperApplication/README.md) package.

Each folder is its own synchronized group in the Xcode project, bound to one target, so new files join the right target without exception lists.

FxPlug rejects parameter IDs 300 to 302 in a generator, so `Core/TextParameters.h` must not use them.

## Tests

```sh
Text/Tests/run.sh
```

Lays text out on the CPU with AddressSanitizer and UndefinedBehaviorSanitizer: the text is centred and sized from the frame, tiles drawn one by one match the frame drawn whole, a half-resolution frame shows the text at half the size, and empty text clears the tile. The Metal copy needs the host and is checked there.

## Checking it in Motion

Build the **Text** scheme, register the build with `pluginkit -a` (see the [root README](../README.md#build-and-test)), relaunch Motion, and add Text · KF from Library > Generators > Keyframeless. "Text" should appear in white in the middle of the canvas, follow edits to the Text field in the inspector, and stay the same relative size when the canvas is zoomed or the render resolution is lowered.
