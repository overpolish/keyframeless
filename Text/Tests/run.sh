#!/bin/sh
# Lay text out and draw it for whole frames and for tiles, without a host or a GPU.
# FxPlug's headers declare the state's parameter reads; nothing links FxPlug.
set -eu
plugin=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sources="$plugin/Text/Plugin"
test_tmp=$(mktemp -d -t text-layout)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
xcrun clang -fobjc-arc -Wall -Wextra -Werror -fsanitize=address,undefined \
  -I "$sources/Core" -I "$sources/Layout" -I "$sources/Render" -F /Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks \
  -framework Foundation -framework CoreText -framework CoreGraphics -framework CoreMedia \
  "$plugin/Tests/LayoutTests.m" "$sources/Layout/TextLayout.m" "$sources/Layout/TextStyle.m" \
  "$sources/Render/TextRaster.m" "$sources/Core/TextState.m" \
  -o "$test_tmp/LayoutTests"
"$test_tmp/LayoutTests"

# The on-screen control's drags, as geometry: no host needed.
xcrun clang -fobjc-arc -Wall -Wextra -Werror -fsanitize=address,undefined \
  -I "$sources/Core" -I "$sources/Layout" -I "$sources/OSC" -I "$plugin/../OnScreenControls/Sources/OnScreenControls/include" \
  -framework Foundation -framework CoreText -framework CoreGraphics \
  "$plugin/Tests/DragTests.m" "$sources/OSC/TextDrag.m" "$sources/Layout/TextLayout.m" "$sources/Layout/TextStyle.m" \
  -o "$test_tmp/DragTests"
"$test_tmp/DragTests"
