# RenderSupport

Metal plumbing every plugin needs, with no FxPlug types: the device, queue and pipelines for each GPU, and the generic passes a render builds on.

- `RSMetal` keeps a command queue, shader library and pipeline cache per GPU for the whole process, with `nextQueue` handing out a few queues in turn so renders a host asks for on several threads run side by side, found by the registry ID the host gives each image. `metalForRegistryID:` loads the plugin's default library from the bundle the package is linked into; tests build one from a library of their own with `initWithDevice:library:`. A pipeline whose vertex or fragment function is missing fails instead of building, because Metal would otherwise accept a pipeline with no fragment stage that draws nothing. `blendingPipelineWithVertex:fragment:format:` gives the premultiplied-over pipeline layered passes need, `computePipelineWithFunction:` a compute pipeline, `textureWithFormat:width:height:` a texture only the GPU touches, kept by the caller, and `scratchTextureWithFormat:width:height:forCommands:` one for a single command buffer's work, which goes back when the buffer completes and is handed out again for the same format and size, so frames reuse a few textures instead of allocating their own; those waiting stay within 128 MB and are let go when the system warns that memory is short, or on `releaseScratchTextures`.
- `RSEncodeDistanceField` measures, for two channels of a coverage texture at once, how far each pixel lies from the shape in it: 0 inside, under half a pixel across a partly covered edge pixel, and beyond it the distance to the edge of the nearest pixel at least half covered, placed by that pixel's own coverage so an edge keeps its place within a pixel, up to a reach that anything further reads. Each pixel also takes the value another texture holds at that nearest shape pixel, so what is drawn around a shape can take on a property of the part it surrounds. Jump flooding finds the nearest pixel in one pass per doubling of the reach, whatever the shape, with the nearest positions held as 16-bit integers, half the traffic of floats.
- `RSEncodeInsideDistanceField` measures the other way, how far each pixel inside a shape lies from its edge, with the same jump flooding run on the shape turned inside out, so taking it from the distance outside gives a signed distance, negative inside.
- `RSEncodeDownsample` reduces a texture by a whole factor, each pixel gathering a block of the source from a given origin, which may lie partly outside it: the average for coverage, the largest value for opacity, or the block's centre for labels that do not average. A distance field measured from a reduced shape costs a fraction of one at full size.
- `RSEncodeCopy` copies a texture into another as a draw, so it lands in whatever pixel format the destination has, with its first pixel at a given origin and the rest of the destination cleared.
- `RSEncodeOver` lays a premultiplied linear picture over the host's own image into the destination, reading that image as the destination holds colour: for an 8-bit destination `RSEncodeCopy` would encode, it is decoded from sRGB, the two mixed in linear light and the result encoded again. `RSEncodeLinearCopy` gives shaders the same image in linear light: it decodes such an 8-bit image from sRGB into a float texture and copies any other as it reads.
- `RSEncodeAccumulate` adds a texture, times a weight, into a sum, or replaces the sum on the first, so renders of one picture at several moments average into one, as motion blur does. The sum is written in place, which needs a GPU with read-write texture tier 2; it reports NO on one without.
- `RSEncodeSmear` smears a picture along how its content moved, one picture's worth of motion blur: each pixel follows the affine motion an owners texture names for it, or a default, the owners lying in a space of their own that an affine map reaches, or the one an optional claims texture names for content drawn apart from the owners' shape, and averages the picture from itself towards where its content ended up, so moving content leaves a trail it covered for part of the time. It is right for content that moves rigidly and only smears what the one picture shows.

## Shaders

`Shaders/RenderSupport.metal` is source, not built by the package. A plugin compiles it into its own default library by including it once from one of its `.metal` files, with `RenderSupport/Shaders` on its `MTL_HEADER_SEARCH_PATHS`:

```metal
#include "RenderSupport.metal"
```

## Tests

```sh
RenderSupport/Tests/run.sh
```

Compiles the shaders and runs the passes on the GPU: each channel's distance field measures its own shape, inside, across a partly covered edge, beyond and past the reach, and carries the value at the nearest shape pixel; a shape-less channel reads the reach; a channel past the fourth is refused; a copy lands pixel for pixel in a byte output and a half-float one; a picture laid over the host's image mixes in linear light in both and shows the image through where it is clear; pictures added with weights average into a sum, the first replacing what it held; the distance inside a shape runs from its edge inwards and is nothing outside; a smear leaves a moving shape's trail at its share of the time and copies still pixels through, and claims decide for pixels apart from the owners' shape but not at it; and pipelines are built once, blending ones apart, compute ones too, and refused for a missing function. Without a Metal device the suite reports that it skipped.
