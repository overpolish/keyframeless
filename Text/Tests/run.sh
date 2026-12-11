#!/bin/sh
# Lay text out and draw it for whole frames and for tiles, and step the
# on-screen control's hover band, without a host or a GPU.
set -eu
plugin=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sources="$plugin/Text/Plugin"
test_tmp=$(mktemp -d -t text-layout)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
xcrun clang -fobjc-arc -Wall -Wextra -Werror -fsanitize=address,undefined \
  -I "$sources/Layout" -I "$sources/Render" -framework Foundation -framework CoreText -framework CoreGraphics \
  "$plugin/Tests/LayoutTests.m" "$sources/Layout/TextLayout.m" "$sources/Render/TextRaster.m" \
  -o "$test_tmp/LayoutTests"
"$test_tmp/LayoutTests"
xcrun clang -Wall -Wextra -Werror -fsanitize=address,undefined -I "$sources/OSC" \
  "$plugin/Tests/HoverTests.c" -o "$test_tmp/HoverTests"
"$test_tmp/HoverTests"
