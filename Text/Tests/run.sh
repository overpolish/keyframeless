#!/bin/sh
# Lay text out for whole frames and for tiles, without a host or a GPU.
set -eu
plugin=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
render="$plugin/Text/Plugin/Render"
test_tmp=$(mktemp -d -t text-raster)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
xcrun clang -fobjc-arc -Wall -Wextra -Werror -fsanitize=address,undefined \
  -I "$render" -framework Foundation -framework CoreText -framework CoreGraphics \
  "$plugin/Tests/RasterTests.m" "$render/TextRaster.m" \
  -o "$test_tmp/RasterTests"
"$test_tmp/RasterTests"
