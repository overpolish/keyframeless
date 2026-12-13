# Registration

## PlugInKit keeps one registration per identifier

Motion and Final Cut Pro run whichever copy of a plugin PlugInKit registered last for its bundle identifier. Every build of a wrapper application carries the same identifier, so a copy in another build directory, or an installed copy in `/Applications/Keyframeless`, can hold the registration while a newer build sits unused. Register the build you mean to test with `pluginkit -a <path to the .pluginkit>`, check it with `pluginkit -m -v -i <identifier>`, and relaunch the host, which loads the registered copy the next time it starts the service. `pluginkit -r` removes a registration and leaves the files on disk.

Verified: MagicMove on macOS 26 (`MagicMove/Tests/README.md` on the `magicmove-next` branch) and Text in Motion 7.0 on macOS 27.2.1 (2026-12-11).

## Where a plugin appears in Motion

Motion lists an FxPlug plugin directly, without a Motion template. A generator appears under Library > Generators, a filter under Library > Filters, each in a category named by the `groupName` of its `ProPlugPlugInGroupList` entry. The name shown is the `displayName` key looked up in the service's `InfoPlist.strings`. Keyframeless plugins share one group, Keyframeless, and are named with a `· KF` suffix (`Text · KF`).

Verified: Text appeared under Generators > Keyframeless in Motion 7.0 on macOS 27.2.1 (2026-12-11).

## Final Cut Pro needs a Motion template

Final Cut Pro shows an FxPlug plugin only through a Motion template, which also decides which parameters the inspector shows and in what order. The published parameter set is bound when the effect is applied, so a template change needs a host relaunch and a freshly applied effect. A template must keep Publish OSC on, or the host never creates the on-screen control. Motion 6.3 and later save `ozml` 5.15, which Final Cut Pro 11 cannot read, so generated templates are pinned to 5.14.

Verified: MagicMove in Final Cut Pro 12.3 and Motion 6.3 on macOS 26.5.1. See the Motion template section of `MagicMove/README.md` on the `magicmove-next` branch. Final Cut Pro 13 and Motion 7 have not been checked against the 5.14 pin.

## Template folders

Final Cut Pro 13 is sandboxed, and Motion 7 shows its published templates under `~/Library/Containers/com.apple.FinalCut/Data/Movies/Motion Templates.localized`. That container's `Movies` is a symbolic link to `~/Movies`, so it is the same per-user folder, `~/Movies/Motion Templates.localized`, not a second one.

Verified: on macOS 27.2.1 (2026-12-11), the container's `Movies` entry is a link to `../../../../Movies`, and a file installed in `~/Movies/Motion Templates.localized` has the same inode through both paths.

## A filter on a title's Title Background sees what is under the title

A Final Cut Title template's Title Background layer is an image drop zone (`Drop Zone` 1, `Type` 3) whose source is a clip named Title Background. Final Cut Pro fills it with the composite of everything under the title, which is how adjustment-layer titles work. An FxPlug filter applied to that layer in the template receives the picture as its one source image, the size of the output, with no source request of its own beyond the destination tile, so a title can draw over and sample the footage. The filter's parameters sit directly under it (`./<parameter ID>`), as in an effect.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-13), Text as an `FxFilter` on the Title Background of the generated `title.moti`, over a 4K clip: every one of 539 renders logged one source image of 3840 by 2160 matching its output tile, the text drew over the footage with no change to the footage's brightness, and the viewer box, the inspector rows and the Creator worked. The node structure follows a Title Background with Gaussian Blur applied, as Motion writes it.

## A title's structure and FCPXML keys

A Motion title that hosts an FxPlug generator holds the generator as a scene node inside a group layer, with the plugin's parameters in the node's Object folder under a plugin group (`./2/1/<parameter ID>`). Final Cut Pro keys each parameter in FCPXML as `9999/<group ID>/<generator node ID>/2/1/<parameter ID>`, so the keys change whenever Motion republishes with new object IDs.

A filter on the title's Title Background is keyed `9999/<group ID>/<Title Background ID>/3/<filter node ID>/<parameter ID>`, the 3 being the layer's filters. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-13) exported every parameter of the generated Text title, its group 103028, Title Background 103029 and filter 103006, as `9999/103028/103029/3/103006/<id>`.

Verified: a Text title published by hand in Motion 7.0, exported from FCP 13.0 on macOS 27.2.1 (2026-12-11); republishing changed the node ID from 103069 to 103072. The generated title pins the group to 103028 and the node to 103006. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11) loads the generated title, pinned to `ozml` 5.14, from Titles > Keyframeless, imports an FCPXML that sets every parameter at `9999/103028/103006/2/1/<id>`, and exports them under the same keys, while Text was a generator.

## A title's clip name

Final Cut Pro names a title clip "<first line> - <template name>" from the first line of the first Motion text layer in the title's scene, and keeps it in step as that text changes. It does so only while the clip's name is still the template name or ends in " - <template name>", so a clip the user renamed keeps its name. A plugin's string parameter never counts, and FxPlug has no call that renames a clip, so a title whose text lives in a plugin keeps the template name unless the user or an FCPXML `name` sets one.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11). A Basic Title showed as "asdasdasd - Basic Title" and followed typing, exporting its text as a `<text>` element, while a Text title stayed "Text". In the disassembly of `-[FFMotionEffect updateDisplayName]` in `PlugIns/MediaProviders/MotionEffect.fxp`, the method checks `isTitle` and `hasText`, compares the current name with the template name and its " - " suffix, walks the scene with `OZScene::begin_t<TXTextInput>`, takes `TXTextLayout::getFirstLine`, and calls `setDisplayName:` with the joined string.

An FCPXML `<title name="…">` sets the clip name on import, and the name survives a round trip: a Text title imported as "Generated title" exported with `name="Generated title"`. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11). This is how captions get names the Timeline Index can search.

