# Keyframeless

Motion graphics plugins for Final Cut Pro and Motion.

## Components

- [Text](Text/README.md): a title that draws its own text over the picture beneath it, the base for Keyframeless titles and captions.
- [OnScreenControls](OnScreenControls/README.md): the base class, drawing and look every plugin's viewer controls share.
- [InspectorControls](InspectorControls/README.md): AppKit rows and controls styled for the FCP and Motion inspectors, including the font picker.
- [PluginHost](PluginHost/README.md): host actions, the refresh clock and parameter shapes for a plugin's own inspector views.
- [ControlGeometry](ControlGeometry/README.md): host-independent geometry for those controls.
- [MotionTiming](MotionTiming/README.md): keyframe timing and Added Motion in plain C: transitions into each destination, easings, and motion during holds.
- [PoseLanes](PoseLanes/README.md): keyframed values kept in a plugin's own custom parameters, each keyframe holding the timing of the move into it, retimable in the host's timeline.
- [RenderSupport](RenderSupport/README.md): per-GPU Metal resources, distance fields and copies into an output texture.
- [ShaderSupport](ShaderSupport/README.md): Shadertoy-style GLSL with Mirage's control directives, transpiled to Metal through glslang and SPIRV-Cross.
- [CodeEditor](CodeEditor/README.md): a GLSL code editor for a plugin's own windows.
- [WrapperApplication](WrapperApplication/README.md): the application each plugin ships inside, which is also its uninstaller.
- [Distribution](Distribution/README.md): the Keyframeless installer.

`Legacy/` holds the archived products and is not part of the build.

## Supported hosts

The plugins support Final Cut Pro 11 and later, and the Motion releases that ship alongside it, on macOS 15.6 or later. Motion templates are saved in a format Final Cut Pro 11 reads. Where a later Final Cut Pro adds behaviour a plugin uses, such as Final Cut Pro 13's keyframe Speed menu, the plugin does the same itself, so a project looks and plays the same in every supported version.

## Build and test

Requires macOS, Xcode, the FxPlug SDK installed under `/Library/Developer/Frameworks`, and CMake and Ninja for the shader transpiler. Before the first build, fetch glslang and SPIRV-Cross and build them into `ThirdParty/build`:

```sh
git submodule update --init ThirdParty/glslang ThirdParty/SPIRV-Cross
ThirdParty/build-transpiler.sh
```

Open `Keyframeless.xcworkspace`, select the **Text** scheme, and build. From the repository root:

```sh
xcodebuild -workspace Keyframeless.xcworkspace -scheme Text \
  -configuration Debug -derivedDataPath DerivedData/Keyframeless build
pluginkit -a "$PWD/DerivedData/Keyframeless/Build/Products/Debug/Text.app/Contents/PlugIns/Text XPC Service.pluginkit"
scripts/test.sh
```

Final Cut Pro shows a plugin through a Motion template generated from the plugin's own parameter registration. After changing parameters, rebuild the committed Motion template and install it for your account; `scripts/test.sh` fails while a committed one is stale:

```sh
scripts/motion-template.py build Text
scripts/motion-template.py install Text
```

PlugInKit keeps one registration per plugin identifier, so Motion and Final Cut Pro run whichever copy was registered last. Register the build you mean to test, check it with `pluginkit -m -v -i com.keyframeless.Text.PlugIn`, and relaunch the host.

`scripts/build-pkg.sh` builds the installer releases ship as: one Keyframeless package with a choice per plugin. Each installed plugin application is also its own uninstaller. See [distribution](Distribution/README.md). After building, `scripts/gen-clangd.sh` configures source indexing.

## Contributing and licensing

See [Contributing](CONTRIBUTING.md) for code organisation and testing guidance.

Source is provided under the [PolyForm Noncommercial license](LICENSE). See the [commercial license](COMMERCIAL-LICENSE.md) and [third-party notices](THIRD-PARTY-NOTICES.md) for additional terms and attribution.
