# Contributing

## Where code belongs

- `Text/` owns the Text generator: its parameters, rendering and inspector.
- `WrapperApplication/` owns the application every plugin ships inside and its uninstaller. Plugins supply only the `KFInstall` entries in their wrapper's Info.plist.
- `Distribution/` and `scripts/build-pkg.sh` build the installer.

A shared package earns its place when a second plugin needs the same code; until then, code stays in the plugin that uses it. Shared packages must build and test on their own.

## Interface and wording

Inspector rows live in Final Cut Pro's inspector, so they match its look. Windows the product owns, such as the workflow extension, keep the system material visible: text and fills are translucent, colour is monochrome with each role chosen by meaning, and menus and popovers open as native menus or panels. A preview always shows what the renderer draws, never a separate approximation.

Use one word per concept. A keyframe is Final Cut Pro's native keyframe; a keypose is a keyframe that also owns the duration and easing of the move arriving at it. A Motion template is the `.moti` file Final Cut Pro needs to show a plugin, and is always called that in full.

Machine learning models are usable only when the licence on their weights permits it. Weights without a licence take the licence of the repository that publishes them; weights published with no licence anywhere are not usable.

## Testing changes

Follow the [build instructions](README.md#build-and-test) and run `scripts/test.sh`. Add regression tests when changing behavior.

For changes involving Motion/FCP lifecycle, interaction, or rendering, also test in the host application. Say what you tested, which application versions you used, and what still needs checking.

[Host behaviour](docs/host/README.md) records what Motion, Final Cut Pro and the FxPlug SDK actually do: coordinate spaces, rendering, parameters, time and registration. Check it before relying on an assumption about the host, and add what you find, with the host versions you saw it in.

Use the repository's conventional commit style, for example `feat(text): ...` or `fix(wrapper): ...`.
