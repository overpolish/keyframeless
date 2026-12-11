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
