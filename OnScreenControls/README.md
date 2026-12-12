# OnScreenControls

The FxPlug side of every plugin's on-screen controls, built on [ControlGeometry](../ControlGeometry/README.md) and [RenderSupport](../RenderSupport/README.md). It holds what each control would otherwise repeat, along with the host behaviour behind it, recorded in [on-screen controls](../docs/host/on-screen-controls.md).

- `OSCControl` implements `FxOnScreenControl_v4`. It fetches the host's APIs afresh in every callback, converts between frame and canvas space, draws each box and its handles with the shared look and its on-screen margin, hit-tests handles before bodies with the same margin, keeps the hover and drag states with their cursors, counts clicks, which the host does not report, forces a redraw only when what the pointer is over changes, and opens and closes one undo group per drag tick. The host reports one integer for what the pointer is over, so the class packs a box's part and the handle on it into that integer.
- A plugin subclasses it and overrides four methods: `boxes:capacity:atTime:` lists the boxes around its content in frame space with the handles each shows (`OSCHandles`), `beginDrag:atTime:` captures what a drag changes from, `continueDrag:atTime:` writes the plugin's parameters for the drag, and `undoNameForDrag:` names the edit, or returns nil for a drag that writes nothing, such as one that only selects. An `OSCDrag` carries the part, the handle (`OSCHandle`), where the press landed and where the pointer is now in frame space, the keys held now, so a plugin can switch to scaling from the centre while Option is down, and the click count.
- For editing content in place, a subclass can also override `keyDown:modifiers:atTime:` to claim keys, which the host then does not act on; `marks:capacity:atTime:` to draw a caret and selections (`OSCMark`) over everything else; `capturesPressesAtTime:` and `pressedOutsideAtTime:` to take a press that lands on no box and end editing, since the host otherwise never passes it on; and `cursorForBodyOfPart:pressed:` to show an I-beam. `inUndoGroup:edit:` wraps a write outside a drag, such as a key's, in one undo group. Only some keys reach a control at all: not Escape, ⌘ shortcuts or dead keys.
- Handles sit on the box's outline: discs on corners and pills lying along their sides, turned with the layer. A box with corner handles has square corners. A box showing a point (`OSCHandlesPoint`) stands for the point at its centre, which may be empty: it draws no outline, only a disc there like a corner's, and a press on the disc, with the handles' reach, drags its body. A side too short on screen to hold its pill clear of the corner discs shows none. Over a handle the cursor is a resize cursor pointing the way that handle moves on screen, which stays right on a turned or flipped layer.
- `OSCTokens.h` is the controls' look by role: line and edge widths, corner radius, margin, handle sizes and reach, the caret's width, and the line, edge, active, caret and selection colours, in screen points and straight-alpha sRGB. A new role gets a token here rather than a literal in drawing code.
- `OSCDrawing` draws box outlines, then handles, then filled shapes for carets and selections into the control's texture, each from one quad with the distance-field shaders in `Shaders/OnScreenControls.metal`, whose structs are in `OSCShaderTypes.h`.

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

`ControlTests.m` and `EditingTests.m` drive a subclass (`TestControl.m`) against a host double that maps frame to canvas at twice the size with an offset: hit testing includes the on-screen margin, handles win over the body under them and reach past their shape, short sides hide their handles, a point is grabbed by its disc alone, only a change of hovered target redraws, a handle's cursor points the way it moves and flips with a mirrored layer, a drag reports its press and pointer in frame pixels with the keys held and every tick in its own undo group, and presses off the boxes start no drag but reach the subclass. Quick presses on one spot of one target count up as clicks, and slow, distant or other-target presses start again; a claimed key is kept from the host with its release; a drag that names no undo group opens none; edits outside a drag run in one group, closed even when they throw; and a caret keeps its width on screen at any zoom and on a mirrored layer. `ShaderTests.m` compiles the shaders and draws through `OSCDrawControls` on the GPU: the dark edge is one band at the corners, the line runs through square corners and round rounded ones, a turned box keeps its line on its sides, partly covered edge pixels keep their colour in straight alpha, several boxes share a pass, none clears the control, discs are filled and ringed, pills lie along their axis, handles sit on top of the line, fills cover their shape and nothing beyond, a turned fill keeps its sides, and fills draw over handles.
