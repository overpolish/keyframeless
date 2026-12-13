# Rendering

## Render calls run in parallel, without parameter access

`renderDestinationImage:sourceImages:pluginState:atTime:error:` is called on several threads at once, and the parameter API is not valid inside it. Everything the render needs has to be captured in `pluginState:atTime:quality:error:` and decoded from the `NSData` it returns. Shared caches used from the render need their own locking.

From the SDK: `FxTileableEffect.h`.

## Choosing the GPU

Each tile names the GPU it lives on through `deviceRegistryID`. Match it against `MTLCopyAllDevices()` and create the command queue, library and pipelines for that device, keeping them per device rather than per frame. The plugin's shaders compile into `default.metallib` in its XPC service bundle; both plugins load it with `newDefaultLibraryWithBundle:` for a class in the plugin.

Verified: MagicMove in Motion and Final Cut Pro on macOS 26, and Text in Motion 7.0 on macOS 27.2.1 (2026-12-11).

## Output pixel format

Read the output texture's `pixelFormat` and build the render pipeline for it rather than assuming one. Drawing through a render pass, rather than blitting, lets a fixed-format source land in whatever format the host chose.

Verified: MagicMove builds its pipeline from the tile's IOSurface pixel format. Which formats each host picks in which project settings has not been recorded.

## Render resolution

A tile's `pixelTransform` maps "idealized, 100% scale, square pixel image units" to the tile's pixels, so its scale along each axis is the render's resolution relative to the full frame. Text divides the rendered image size by that scale to get the full-resolution frame and lays out in it, so a size in pixels looks the same at any preview resolution. In Final Cut Pro, a filter in a title template sees that frame at the template's own size, scaled to the project's: in a 3840×2160 project, a 1920×1080 template renders 3840×2160 tiles with a pixel transform of scale 2 (Verified: Text in FCP 13.0, 2026-12-13). The on-screen control must lay out in the same frame (on-screen-controls.md).

From the SDK: `FxImageTile.h`. Verified: in Motion 7.0 on macOS 27.2.1 (2026-12-11), Text's Size scales the text as expected at full resolution. Unverified: that Motion 7.0 and FCP 13.0 put a reduced preview resolution into this transform for a generator, and how non-square pixels show up in it. Check by lowering the canvas's render resolution and confirming the text keeps its size relative to the frame.

## Output tile contents

Unverified: Text clears every tile before drawing on the assumption that the host does not hand over a cleared texture. Confirm by drawing nothing into a tile and looking for garbage.

## Render time shows up as lag behind the on-screen control

While the canvas zooms, Motion redraws the on-screen control at the new zoom straight away but shows the generator's picture only once its render for that zoom finishes, so a slow render makes the picture trail the control and catch up when zooming stops. Each zoom step is a new render at a new scale, so nothing from the previous step can be reused unless the plugin caches it. Keep per-frame CPU work and uploads proportional to what the plugin draws, not to the frame.

Verified: Text in Motion 7.0 on macOS 27.2.1 (2026-12-11). Uploading the whole frame each render (about 4.5 ms at 1080p and 19 ms at 4K) made the text trail its box visibly. Drawing only the text's region, about 0.6 ms, made it much better, but the edge of a "T" still crossed a box that hugged the glyphs during big zooms: the picture stays a render behind however fast the render is. A control drawn around content needs a margin on screen to absorb that.

## A project can stop asking for frames after a parameter changes

In one project Final Cut Pro stopped re-rendering a title after an on-screen control wrote its Position: the control's box followed the drag, because the control draws from the parameters it reads on each pointer event, but the picture kept the old position, or showed a frame from before an earlier drag, until the playhead moved. Logging every `pluginState:atTime:quality:error:` and render call, on entry and on return, showed that the host made no call of either kind, for any title, from the first write until the scrub, so nothing in the plugin was failing or stuck; every write succeeded, and every render it did ask for drew the new position. The same titles with the same footage, zoom, grade, imported parameters and stacking, imported fresh into new projects, followed every drag. Suspect the project's own state, such as its render files, before the plugin; File > Delete Generated Project Files clears them.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-13), in the project `scripts/stress/text-realistic.py` writes, after it had been background rendered and edited. Unverified: that deleting its render files restores the redraws.

## Filters that move pixels need the full buffer

A filter whose output pixel can come from anywhere in the input, such as a transform, must declare `kFxPropertyKey_NeedsFullBuffer` and `kFxPropertyKey_ChangesOutputSize`. Without the full buffer the host tiles the render in full-width horizontal bands and stops before covering a grown output, clipping moved content along a horizontal band edge. Answering `sourceTileRect:` per tile does not change which bands the host requests.

Verified: MagicMove, recorded in `MagicMove/Architecture.md` on the `magicmove-next` branch. Host versions were not recorded there.

## Fonts a plug-in ships

A font registered with `CTFontManagerRegisterFontsForURL` at process scope in the plug-in's XPC service is available to its renders, its on-screen control and its inspector views, and to no other app; the host's own font menus never list it. Named instances of a variable font resolve by PostScript name, such as `Montserrat-ExtraBold` from `Montserrat-VariableFont_wght.ttf`.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11): Text's Rise template drew in Montserrat ExtraBold and Box in Instrument Serif, both registered from the plug-in's resources.

## Shaders compiled while the plug-in runs

Unverified. Text compiles each layer's shader from Metal source with `newLibraryWithSource:options:error:` inside its XPC service, once per source and pixel format, and keeps the pipelines per GPU. It works in a plain process on macOS 26.2 (ShaderSupport's tests); whether FCP 11 or 12's sandbox allows it in the service, and how long a first compile stalls a render there, has not been checked yet.
