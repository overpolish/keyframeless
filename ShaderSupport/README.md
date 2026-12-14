# ShaderSupport

Runs Shadertoy-style GLSL on Metal, with no FxPlug types and no knowledge of any plugin: it reads the controls a shader declares, wraps it with what the host supplies, transpiles it through glslang and SPIRV-Cross, and builds and encodes its pipelines.

- `SSDirectives` reads Mirage's directive syntax: a `// #float`, `#int`, `#bool`, `#color` or `#point` comment directly above the uniform it feeds, with `label=`, `min=`, `max=`, `default=` and any other attribute a host wants (`osc`, `space=box`). Each becomes an `SSParameter` with its range, default and the uniform's GLSL type, and the uniform's line is blanked so every other line keeps its number. A malformed directive is reported on its own line, a mismatched or repeated uniform on the uniform's.
- `SSHost` describes what a host puts around every shader: a number of vec4 lanes it fills, GLSL declarations naming them and adding helpers, declarations added once for each control of a kind with its name and place filled in, the textures it binds, extra outputs the shader may write through the host's helpers, and the expression `mainImage` receives as its coordinate.
- `SSTranspile` wraps a source for a host and compiles it: one std140 block of vec4s holds the host's lanes then one per control, each control's uniform name defined as a read of its lane by the declared type, then the host's declarations, the author's source from line 1, and a `main` that calls `mainImage`. Everything the wrapper adds sits at line 1000000 or past it, so glslang's first error is reported on the author's line, or line 0 when it is the wrapper's. The result holds the Metal source, the reflected buffer, texture and sampler indices (NSNotFound for a texture the shader never samples, which must stay unbound; only the resources a shader reads are emitted and reflected, though the prelude declares every one, so a host can skip making a texture no shader reads), and the parameters. The most recent results are kept, keyed by the host's contents and the full source.
- `SSPipelines` compiles a shader's Metal source into a render pipeline per set of pixel formats on one GPU, blending each extra output over its target by its alpha so a shader that leaves one alone changes nothing there, keeping the most recent, and `SSEncodeShader` draws it over the whole target with its lanes and named textures.

## Building

The package links `ThirdParty/build/lib/libshadertranspiler.a`, built from the glslang and SPIRV-Cross submodules by:

```sh
git submodule update --init ThirdParty/glslang ThirdParty/SPIRV-Cross
ThirdParty/build-transpiler.sh
```

The script needs CMake and Ninja and builds both architectures by default.

## Tests

```sh
ShaderSupport/Tests/run.sh
```

Builds the transpiler first if it is missing. Checks that each directive kind reads its range, default, label and attributes and blanks its uniform's line; that directive problems are reported on the right line; that a compile error lands on the author's line and a wrapper error on none; that an equal source and host compile once and an unsampled texture binds nowhere; and that a compiled shader drawn on the GPU sees the host's lane, its controls' values and the host's declarations for each, Metal's pixel centres and the bound texture, and writes the host's output over its own target only where it says.
