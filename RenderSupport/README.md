# RenderSupport

Metal plumbing every plugin needs, with no FxPlug types: the device, queue and pipelines for each GPU, and the pass that fills CPU-drawn coverage masks into an output texture.

- `RSMetal` keeps one command queue, shader library and pipeline cache per GPU for the whole process, found by the registry ID the host gives each image. `metalForRegistryID:` loads the plugin's default library from the bundle the package is linked into; tests build one from a library of their own with `initWithDevice:library:`. A pipeline whose vertex or fragment function is missing fails instead of building, because Metal would otherwise accept a pipeline with no fragment stage that draws nothing.
- `RSDrawMasks` clears an output texture and fills one-byte coverage masks, stored bottom row first, into it in order, each at its origin in its straight-alpha colour, premultiplied by the colour's alpha and the coverage and drawn over the ones before. `blendingPipelineWithVertex:fragment:format:` gives the premultiplied-over pipeline layered passes need. Only each mask's area is uploaded and drawn, so small masks cost the same in any size of output, and the fill is a draw, so it lands in whatever pixel format the host chose. The colour is applied on the GPU at full precision, so the CPU only decides shape.

## Shaders

`Shaders/RenderSupport.metal` is source, not built by the package. A plugin compiles it into its own default library by including it once from one of its `.metal` files, with `RenderSupport/Shaders` on its `MTL_HEADER_SEARCH_PATHS`:

```metal
#include "RenderSupport.metal"
```

## Tests

```sh
RenderSupport/Tests/run.sh
```

Compiles the shaders and draws with them on the GPU: a mask lands at its origin in the colour in proportion to its coverage with everything else cleared, the colour's alpha is premultiplied, a half-float output gets the same picture, a mask past the edge is cut rather than failing, an empty one only clears, layers draw over each other in order, and pipelines are built once, blending ones apart, and refused for a missing function. Without a Metal device the suite reports that it skipped.
