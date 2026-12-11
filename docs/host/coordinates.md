# Coordinates

## Pixel space is y up

`FxImageTile.imagePixelBounds` and `tilePixelBounds` are `FxRect`s (`left`, `bottom`, `right`, `top`) in the host's pixel space, with y increasing upwards. `imagePixelBounds` is the whole output frame and `tilePixelBounds` the part of it one render call fills.

From the SDK: `FxImageTile.h`, `FxTypes.h`.

## Texture rows start at the bottom

The Metal texture `-[FxImageTile metalTextureForDevice:]` returns stores the tile's bottom edge in row 0, matching y-up pixel space. A Core Graphics bitmap context stores its top row first, so a CPU raster copied into the texture row for row comes out upside down. Either flip the context's CTM (translate by the height, scale y by -1) before drawing, or flip the rows on upload.

Verified: Text drew its string upside down in Motion 7.0 on macOS 27.2.1 (2026-12-11) when it copied a top-row-first Core Graphics buffer straight into the texture; flipping the CTM fixed it.

## Reduced-resolution renders

A plugin that declares `kFxPropertyKey_PixelTransformSupport` as `kFxPixelTransform_ScaleTranslate` may be asked for a smaller image than the project size: previews at reduced quality, proxies, thumbnails. The image's pixel bounds shrink and `pixelTransform` maps image space to that pixel space; `inversePixelTransform` maps back. Sizes derived from the frame's pixel bounds scale with the render, while sizes meant in project pixels must go through the inverse pixel transform. Non-square pixel formats show up the same way, as a scale that differs between x and y.

Verified: MagicMove keeps its render geometry in square image space via the inverse pixel transform so that preview scaling, proxies and non-square pixels do not distort it, and measures thumbnails, whose rounded bounds place the frame only to within about 2%. Host versions were not recorded; see `MagicMove/Architecture.md` and `PluginHost/Sources/PluginHost/include/KFEffect.h` on the `magicmove-next` branch.

## Where a generator's frame sits

Unverified: Text centres its text on the midpoint of `imagePixelBounds` and does not assume the frame starts at the origin. Whether Motion and Final Cut Pro put a generator's frame around the origin or at (0, 0) has not been recorded; log `imagePixelBounds` from a render to settle it.
