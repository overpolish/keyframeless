# Contributing

## Where code belongs

- `MagicMove/` owns FxPlug integration, parameter registration, persistence, undo, and the plugin inspector.
- `MotionTiming/` owns deterministic timing and Added Motion evaluation, independent of host APIs and UI.
- `InspectorControls/` owns reusable AppKit layout and interaction. Plugins supply values, actions, and host-specific behavior.
- `PluginPreferences/` stores user preferences. Plugins define their schemas and apply them to newly created content.
- `RenderSupport/` owns reusable Metal resources and rendering operations. Image tiles and host parameter access remain in plugin adapters.

Shared packages should build on their own. Keep plugin-specific code in the plugin. See [MagicMove architecture](MagicMove/Architecture.md) for how the parts fit together and the host behavior they need to preserve.

## Interface and wording

Inspector rows live in Final Cut Pro's inspector, so they match its look and are built from `InspectorControls`. Windows the product owns, such as the workflow extension, keep the system material visible: text and fills are translucent, colour is monochrome with each role chosen by meaning, and menus and popovers open as native menus or panels. A preview always shows what the renderer draws, never a separate approximation.

Use one word per concept. A keyframe is Final Cut Pro's native keyframe; a keypose is a keyframe that also owns the duration and easing of the move arriving at it. A Motion template is the `.moti` file Final Cut Pro needs to show a plugin, and is always called that in full.

Machine learning models are usable only when the licence on their weights permits it. Weights without a licence take the licence of the repository that publishes them; weights published with no licence anywhere are not usable.

## Testing changes

Follow the [build instructions](README.md#build-and-test) and run the relevant [test suites](MagicMove/Tests/README.md). Add regression tests when changing behavior. Changes to parameter identifiers or saved values must still allow existing documents to open correctly.

Changing which controls a plugin registers, or their order, changes the Final Cut Pro inspector, so regenerate its Motion template with `scripts/motion-template.py build` and commit the result. The test script fails when the committed template no longer matches the code.

For changes involving Motion/FCP lifecycle, interaction, or rendering, also test in the host application. In the pull request, say what you tested, which application versions you used, and what still needs checking.

Use the repository's conventional commit style, for example `fix(MagicMove): ...` or `feat(InspectorControls): ...`.
