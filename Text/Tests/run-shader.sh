#!/bin/sh
# Compile the plugin's shaders and draw the on-screen control's outline on the GPU.
set -eu
plugin=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
render="$plugin/Text/Plugin/Render"
test_tmp=$(mktemp -d -t text-shader)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
xcrun -sdk macosx metal -c "$render/TextShaders.metal" -o "$test_tmp/TextShaders.air"
xcrun -sdk macosx metallib "$test_tmp/TextShaders.air" -o "$test_tmp/TextShaders.metallib"
xcrun clang -fobjc-arc -Wall -Wextra -Werror -fsanitize=address,undefined \
  -I "$render" -framework Foundation -framework Metal \
  "$plugin/Tests/ControlShaderTests.m" -o "$test_tmp/ControlShaderTests"
"$test_tmp/ControlShaderTests" "$test_tmp/TextShaders.metallib"
