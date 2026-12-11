# Text

An FxPlug generator that draws its own text, so titles and captions do not depend on Motion's text layers or on how a Motion title template is built. It appears in Motion under Library > Generators > Keyframeless.

It currently registers no parameters and renders a transparent frame.

## Layout

- `Text/Plugin/` is the XPC service PlugInKit registers: `Core/TextPlugin.m` is the generator, and `Info.plist` declares it to the hosts as an `FxGenerator` in the Keyframeless group.
- `Text/Wrapper Application/` holds the wrapper application's Info.plist and its one-line `main()`; everything else comes from the [WrapperApplication](../WrapperApplication/README.md) package.

FxPlug rejects parameter IDs 300 to 302 in a generator, so the parameter table must not use them.

## Checking it in Motion

Build the **Text** scheme, register the build with `pluginkit -a` (see the [root README](../README.md#build-and-test)), relaunch Motion, and look under Library > Generators > Keyframeless. Dragging Text into a project adds a layer that draws nothing.
