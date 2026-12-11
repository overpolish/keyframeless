#!/bin/sh
# Compile the package's shaders and draw with them on the GPU.
set -eu
package=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sources="$package/Sources/RenderSupport"
test_tmp=$(mktemp -d -t render-support)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
xcrun -sdk macosx metal -c "$package/Shaders/RenderSupport.metal" -o "$test_tmp/RenderSupport.air"
xcrun -sdk macosx metallib "$test_tmp/RenderSupport.air" -o "$test_tmp/RenderSupport.metallib"
xcrun clang -fobjc-arc -Wall -Wextra -Werror -fsanitize=address,undefined \
  -I "$sources/include" -framework Foundation -framework Metal \
  "$package/Tests/RenderSupportTests.m" "$sources/RSMetal.m" "$sources/RSRaster.m" \
  -o "$test_tmp/RenderSupportTests"
"$test_tmp/RenderSupportTests" "$test_tmp/RenderSupport.metallib"
