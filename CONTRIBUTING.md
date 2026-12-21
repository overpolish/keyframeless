# Contributing

## Where code belongs

- `Text/` owns the Text generator: its parameters, layout, rendering of its content, inspector, and what its on-screen control's boxes are and what dragging them writes.
- `ControlGeometry/` holds host-independent control geometry in plain C.
- `MotionTiming/` holds keyframe timing and Added Motion in plain C, with no Foundation, FxPlug or UI code.
- `PoseLanes/` holds keyframed values in a plugin's custom parameters: the keypose each keyframe holds, with the transition into it, slots claimed at run time, sampling through MotionTiming, and the keypose menu with the diamond's halves. Plugins register their slots and describe their controls; nothing here knows a plugin's parameters.
- `RenderSupport/` holds Metal plumbing shared by every plugin: per-GPU resources, distance fields and copies.
- `ShaderSupport/` turns Shadertoy-style GLSL with control directives into Metal pipelines, knowing nothing of what a host gives the shader.
- `CodeEditor/` holds the GLSL code editor, with no FxPlug code and no plugin's vocabulary.
- `ThirdParty/` holds glslang and SPIRV-Cross as submodules and the script that builds them.
- `OnScreenControls/` holds the FxPlug side of on-screen controls: a base class each plugin's control subclasses, the drawing pass, shaders and look tokens.
- `InspectorControls/` holds AppKit inspector rows and controls, with no FxPlug code.
- `PluginHost/` holds the FxPlug side of a plugin's own inspector views: host actions, the refresh clock and parameter registration shapes.
- `WrapperApplication/` owns the application every plugin ships inside and its uninstaller. Plugins supply only the `KFInstall` entries in their wrapper's Info.plist.
- `Distribution/` and `scripts/build-pkg.sh` build the installer.

Infrastructure every plugin needs lives in shared packages from the start; behaviour, such as timing or what a parameter means, stays in its plugin until a second plugin needs the same thing. Shared packages build and test on their own and never contain a plugin's parameter identifiers. They ship shaders as source, which a plugin includes from one of its `.metal` files so they compile into its default library.

## Interface and wording

Inspector rows live in Final Cut Pro's inspector, so they match its look. Windows the product owns, such as the workflow extension, keep the system material visible: text and fills are translucent, colour is monochrome with each role chosen by meaning, and menus and popovers open as native menus or panels. A preview always shows what the renderer draws, never a separate approximation.

Use one word per concept. A keyframe is Final Cut Pro's native keyframe; a keypose is a keyframe that also owns the duration and easing of the move arriving at it. A Motion template is the `.moti` file Final Cut Pro needs to show a plugin, and is always called that in full.

Machine learning models are usable only when the licence on their weights permits it. Weights without a licence take the licence of the repository that publishes them; weights published with no licence anywhere are not usable.

## Testing changes

Follow the [build instructions](README.md#build-and-test) and run `scripts/test.sh`. Add regression tests when changing behavior.

For changes involving Motion/FCP lifecycle, interaction, or rendering, also test in the host application. Say what you tested, which application versions you used, and what still needs checking.

[Host behaviour](docs/host/README.md) records what Motion, Final Cut Pro and the FxPlug SDK actually do: coordinate spaces, rendering, parameters, time and registration. Check it before relying on an assumption about the host, and add what you find, with the host versions you saw it in.

Use the repository's conventional commit style, for example `feat(text): ...` or `fix(wrapper): ...`.
