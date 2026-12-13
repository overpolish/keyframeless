# On-screen controls

## Declaring one

An on-screen control is its own class in the plugin's XPC service, listed in `ProPlugPlugInList` with the protocol `FxOnScreenControl` and a `supportedPlugins` array naming the UUID of the plugin it draws for. The host creates it alongside the plugin. In Final Cut Pro the plugin's Motion template must also have Publish OSC on (see [registration](registration.md)).

Verified: MagicMove in Final Cut Pro 12.3 and Motion 6.3 on macOS 26.5.1.

## Canvas space is the drawing surface's pixels

A control that answers `drawingCoordinates` with `kFxDrawingCoordinates_CANVAS` receives pointer positions in canvas space, and draws into `destinationImage`. Canvas coordinates are the pixels of that image's surface, not the `width` and `height` the draw call passes, so lay geometry out on the texture's (or IOSurface's) size. Canvas y increases upwards, and the texture's first row is its bottom, so canvas y = 0 is normalized device y = +1 in a Metal pass: `ndc = (2x / width - 1, 1 - 2y / height)`. It follows that a fragment shader's `[[position]]` is the fragment's canvas position, which lets a control measure distances to its geometry in the shader.

Verified: MagicMove's box, handles and rings tracked the image in Final Cut Pro 12.3 and Motion 6.3 on macOS 26.5.1 with this mapping (`RSOSCMetalPoint` in `RenderSupport` on the `magicmove-next` branch). Line widths given in screen points need `backingScaleFactor` to become surface pixels; from the SDK, `FxOnScreenControlAPI_v3`.

Verified for `[[position]]`: Text draws its box outline from distances measured from `[[position]]`, and the outline sat on its box in Motion 7.0 on macOS 27.2.1 (2026-12-11).

## The control's pixels are straight alpha

The host composites the control's image as straight (unpremultiplied) alpha: it multiplies each pixel's colour by its alpha itself. Write the full colour with the coverage in alpha alone. Premultiplied output is darkened a second time, so a translucent band at alpha 0.45 shows at 0.45 × 0.45 ≈ 0.2, and an anti-aliased edge pixel at half coverage drops to a quarter, which makes edges look aliased.

Verified: Text in Motion 7.0 on macOS 27.2.1 (2026-12-11). With premultiplied output, a white band at alpha 0.45 measured 52/255 over black in a screenshot, which is 0.45², and its anti-aliased edge showed as hard steps. MagicMove wrote premultiplied colour too, so its translucent fills and edges were dimmer than intended.

## Object space is the frame normalized

`convertPointFromSpace:...` with `kFxDrawingCoordinates_OBJECT` works in the object's frame normalized to 0...1 from its bottom-left corner, the same convention as FxPlug point parameters. Converting object to canvas carries every transform the host applies to the layer, so geometry computed in the frame lines up with the picture however the layer is moved, scaled or rotated. `objectWidth:height:pixelAspectRatio:` gives the frame's size in pixels; for a generator the object is the generator itself.

Verified: MagicMove, through `OSCBoxObjectFromPixel` and the conversions in `OSCViewerControl.m` on the `magicmove-next` branch. Point parameters: from the SDK, `FxParameterAPI.h`.

## A filter's frame is its input

For a filter, `objectWidth:height:pixelAspectRatio:` and `objectBounds` give the size of the layer the filter sits on, which need not be the frame the render works in. `inputWidth:height:pixelAspectRatio:` gives the input frame's size, the full-resolution frame the render's pixel transform describes, so geometry laid out for the render uses it.

Verified: Text, a filter on the Title Background of its title template, in FCP 13.0 on macOS 27.2.1 (2026-12-13), in a 3840×2160 project. The render's tiles were 3840×2160 with a pixel transform of scale 2, a 1920×1080 frame, the template's own size. The control reported the object as 3840×2160 with `objectBounds` −1920,−1080 3840×2160, and the input as 1920×1080. Laid out in the object's size, the box on the picture was half the size of the text; laid out in the input's, it matched. Unverified: what `inputWidth` reports for a generator.

## Host API objects last one callback

`apiForProtocol:` returns a proxy that is only good for the callback it was fetched in. Fetch it again in each callback; Motion crashed closing an undo group through a proxy kept from an earlier one.

Verified: MagicMove in Motion 6.3 on macOS 26.5.1.

## Undo groups belong to one callback

FxPlug scopes an undo group to the thread that opened it, and control callbacks arrive on a concurrent queue, so a group opened in `mouseDown` and closed in `mouseUp` can close on a thread that never opened one, which faults the host. Open and close the group inside each drag callback around that tick's writes.

Verified: MagicMove in Motion and Final Cut Pro on macOS 26.

## Redraws

A control cannot ask to be redrawn: `FxOnScreenControlAPI` has no such call, and once the playhead stops the host sends no further draw calls. The `forceUpdate` flag on the pointer and key callbacks is the only way to get one, so anything a control hides or changes outside those callbacks has to wait for the next pointer event or for the plugin to change a parameter. A parameter write adds an undo entry that no parameter type or flag avoids, so it cannot drive an animation either. A control cannot animate: give it states that change on pointer events instead, such as a colour on hover.

FxPlug has no hidden way either. The plugin side of the bridge sends the host one on-screen control message, `hostSession:processOSCTransaction:reply:`, and only from `FxRemoteOSCHandler`'s public geometry getters and `setCursor:`; everything else a control learns arrives with each callback. `FxCommandAPI_v2`'s `movePlayheadToTime:error:`, which reaches the host without a parameter write, cannot drive a timer from a control either: asked for from a main-queue timer outside any callback, the control's API manager returns nil for `FxCommandAPI_v2` and `FxTimingAPI_v4` alike. A caret therefore cannot blink. FCP's own titles blink because FCP's text tool draws them natively.

From the binary: `FxPlug.framework` dated 2026-01-28, read with `strings` and `otool`, 2026-12-11. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11), with a temporary spike that logged every tick with both APIs nil and the caret never changing.

Verified: MagicMove in Motion and Final Cut Pro on macOS 26 (`OSCViewer/README.md` and `PluginHost/Sources/PluginHost/include/KFOSCPlayheadNudge.h` on the `magicmove-next` branch), and measured with Text in Motion 7.0 on macOS 27.2.1 (2026-12-11): with a clock-driven hover band, each draw followed a `mouseMoved` that set `forceUpdate` within 1 to 12 ms, and with the pointer held still the band stayed at 18% of its growth for two seconds with no draw at all. Moved slowly, the band never visibly grew.

## FCP's own text editing look

FCP's text tool (`-[TXTextTool newPrimitivesForContext:userInfo:]` in TextFramework) fills selections with `+[LKColor ozTextToolSelectionColor]`, sRGB red 0.7, green 0.7, blue 1.0 at alpha 0.5, over the text with ordinary source-over blending; it is a fixed colour, not the system accent. Its caret takes the text's own colour at the caret, opaque, 2 wide. Keyframeless matches the selection, and draws its caret white at the user's request.

From the binary: FCP 13.0's Ozone and TextFramework, read with `otool`, 2026-12-11.

## Diagnostics

The host starts the control as a launchd XPC service that inherits nothing from the shell or the application, so environment variables cannot switch on logging. Arm diagnostics with a file the control checks, and read them with `log show`.

Verified: MagicMove in Motion on macOS 26.

## Point parameters and the host's own handles

Unverified: whether Motion and Final Cut Pro draw their own crosshair for a point parameter when the plugin also supplies a control. Check by adding Text in each host and looking for a second handle at the text's centre.

## Modifier keys during a drag

Every pointer callback carries the modifier keys held at that moment as `FxModifierKeys`, so a control can switch mode mid-drag, as Option switches a Text resize to scaling from the centre.

From the SDK: `FxOnScreenControl.h`. Unverified: that Motion 7.0 and FCP 13.0 report Option in `mouseDragged` when it is pressed or released after the drag began. Check by pressing Option partway through a corner drag on Text.

## Cursors

`FxOnScreenControlAPI` `setCursor:` takes any `NSCursor`; OnScreenControls sets an open or closed hand over a box and a frame-resize cursor over a handle, chosen from the box's own axes on the canvas. Choosing from the direction between the box's centre and the handle gave a wide box's corners a sideways cursor, because a corner of a wide box lies nearly level with its centre.

Verified: Motion 7.0 on macOS 27.2.1 (2026-12-11) shows the macOS 15 frame-resize cursors as given, diagonal on corners and sideways on side pills, on a wide text box. Unverified: FCP 13.0, and a rotated layer.

## Presses and keys for typing on the picture

A control gets no click count, but two presses on the same spot within `NSEvent.doubleClickInterval` arrive as two `mouseDown` callbacks and can be read as a double-click. Once a control claims keys (`*didHandle = YES` in `keyDown`), they reach it and FCP no longer acts on them: a claimed Space does not start playback. `keyPressed` carries the event's first character rather than strictly ASCII: letters and digits as themselves, Space `0x20`, Return `0x0D`, Delete `0x7F`, and the arrows as AppKit's function-key codes (`0xF702` left, `0xF703` right). The position passed with a key is meaningless (`-0.4, 1.2` every time), so a caret has to follow presses, not key events. Escape, ⌘ shortcuts such as ⌘Z, and the dead key of ⌥E never reach the control, and FCP did nothing for Escape or ⌘Z either. Several control instances can exist at once, so state such as a pending double-click belongs to one instance. A press reaches `mouseDown` only where the control's hit test returned a part: a press outside every part goes to the host alone, so to notice it a control must claim the whole canvas in its hit test, and the host then does not act on that press.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11), with temporary logging in `OSCControl`: double-clicks on Text's box 0.13 to 0.25 s apart, the keys above logged and claimed, Space claimed without playback, and nothing logged for Escape, ⌘Z or ⌥E E. Also verified there the same day: Text's editing on the picture, built on these keys, types, deletes, moves the caret and undoes a key at a time; and a press outside the box, which the hit test did not claim, never reached `mouseDown`, so editing did not end. Unverified: that claiming the canvas in the hit test passes those presses on. Unverified: Motion 7.0, the up and down arrows, forward delete, and whether a key repeats while held.

## Reading parameters during a drag

Verified in FCP (2026-12-12, from Text's point-drag log): reading Text's whole state again inside `mouseDragged` returned a state whose text or size was empty, so its layout failed on every tick, while the press had read it fine. Text's box drags never read during a drag; they keep what they need from the press, and point drags now do the same (`Text/Text/Plugin/OSC/TextOSC+Points.m`). Which parameter read comes back empty has not been narrowed down.
