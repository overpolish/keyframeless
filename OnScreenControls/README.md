# OnScreenControls

The FxPlug side of every plugin's on-screen controls, built on [ControlGeometry](../ControlGeometry/README.md) and [RenderSupport](../RenderSupport/README.md). It holds what each control would otherwise repeat, along with the host behaviour behind it, recorded in [on-screen controls](../docs/host/on-screen-controls.md).

- `OSCControl` implements `FxOnScreenControl_v4`. It fetches the host's APIs afresh in every callback, converts between frame and canvas space, draws each box with the shared look and its on-screen margin, hit-tests with the same margin, keeps the hover and drag states with their cursors, forces a redraw only when the hovered part changes, and opens and closes one undo group per drag tick.
- A plugin subclasses it and overrides four methods: `boxes:capacity:atTime:` lists the boxes around its content in frame space, `beginDragOfPart:atTime:` captures what a drag moves from, `dragPart:by:frame:atTime:` writes the plugin's parameters for the pointer's offset, and `undoNameForPart:` names the edit. Keys stay the host's.
- `OSCTokens.h` is the controls' look by role: line and edge widths, corner radius, margin, and the line, edge and active colours, in screen points and straight-alpha sRGB. A new role gets a token here rather than a literal in drawing code.
- `OSCBoxDrawing` draws box outlines into the control's texture, each from one quad with the distance-field shader in `Shaders/OnScreenControls.metal`, whose struct is `OSCShaderTypes.h`.

Frame space is the layer's own pixels, origin at the bottom-left, y up; object space, which the host converts to the canvas, is the same frame normalized to 0...1. A control cannot animate, because the host redraws it only on pointer events, so its states change at once.

## Using it in a plugin

Link the `OnScreenControls` product into the plugin's XPC service, list the subclass as an `FxOnScreenControl` in the service's `ProPlugPlugInList` with the plugin's UUID in `supportedPlugins`, and compile the shaders into the plugin's library by including them from one of its `.metal` files:

```metal
#include "RenderSupport.metal"
#include "OnScreenControls.metal"
```

with `RenderSupport/Shaders`, `OnScreenControls/Shaders` and `OnScreenControls/Sources/OnScreenControls/include` on the target's `MTL_HEADER_SEARCH_PATHS`. The package imports the FxPlug SDK's headers but never links FxPlug; the plugin carries the framework.

## Tests

```sh
OnScreenControls/Tests/run.sh
```

`ControlTests.m` drives a subclass against a host double that maps frame to canvas at twice the size with an offset: hit testing includes the on-screen margin, only a change of hovered part redraws, a drag reports the pointer's offset in frame pixels with every tick in its own undo group, and presses off the boxes start nothing. `BoxShaderTests.m` compiles the shaders and draws through `OSCDrawBoxes` on the GPU: the dark edge is one band at the corners, the line runs through square corners and round rounded ones, a turned box keeps its line on its sides, partly covered edge pixels keep their colour in straight alpha, several boxes share a pass, and none clears the control.
