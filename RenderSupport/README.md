# RenderSupport

Metal plumbing every plugin needs, with no FxPlug types: the device, queue and pipelines for each GPU, and the pass that fills a CPU-drawn coverage mask into an output texture.

- `RSMetal` keeps one command queue, shader library and pipeline cache per GPU for the whole process, found by the registry ID the host gives each image. `metalForRegistryID:` loads the plugin's default library from the bundle the package is linked into; tests build one from a library of their own with `initWithDevice:library:`. A pipeline whose vertex or fragment function is missing fails instead of building, because Metal would otherwise accept a pipeline with no fragment stage that draws nothing.
- `RSDrawMask` clears an output texture and fills a one-byte coverage mask, stored bottom row first, into it at an origin in a straight-alpha colour, writing it premultiplied by the colour's alpha and the coverage. Only the mask's area is uploaded and drawn, so a small mask costs the same in any size of output, and the fill is a draw, so it lands in whatever pixel format the host chose. The colour is applied on the GPU at full precision, so the CPU only decides shape.

## Shaders

`Shaders/RenderSupport.metal` is source, not built by the package. A plugin compiles it into its own default library by including it once from one of its `.metal` files, with `RenderSupport/Shaders` on its `MTL_HEADER_SEARCH_PATHS`:

```metal
#include "RenderSupport.metal"
```

## Tests

```sh
RenderSupport/Tests/run.sh
```

Compiles the shaders and draws with them on the GPU: a mask lands at its origin in the colour in proportion to its coverage with everything else cleared, the colour's alpha is premultiplied, a half-float output gets the same picture, a mask past the edge is cut rather than failing, an empty one only clears, and pipelines are built once and refused for a missing function. Without a Metal device the suite reports that it skipped.
