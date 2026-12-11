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

# The Font row against a host double, built with the packages it uses. The
# row imports them as modules, so each gets a module map here.
inspector="$plugin/../InspectorControls/Sources/InspectorControls"
host="$plugin/../PluginHost/Sources/PluginHost"
printf 'module InspectorControls { umbrella header "%s/include/InspectorControls.h" export * }\n' "$inspector" > "$test_tmp/InspectorControls.modulemap"
printf 'module PluginHost { umbrella header "%s/include/PluginHost.h" export * }\n' "$host" > "$test_tmp/PluginHost.modulemap"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
  -I "$sources/Core" -I "$sources/Inspector" -F /Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks \
  -I "$inspector/include" -fmodule-map-file="$test_tmp/InspectorControls.modulemap" \
  -I "$host/include" -fmodule-map-file="$test_tmp/PluginHost.modulemap" \
  -framework AppKit -framework Foundation -framework CoreMedia \
  "$plugin/Tests/FontRowTests.m" "$sources/Inspector/TextFontRow.m" "$host"/*.m \
  "$inspector/ICFontRow.m" "$inspector/ICFontCatalog.m" "$inspector/ICPopUpButton.m" "$inspector/ICInspectorRow.m" \
  "$inspector/InspectorTokens.m" "$inspector/ICValueTextField.m" "$inspector/ICValueFieldEditor.m" \
  "$inspector/ICValueTextField+Scrub.m" "$inspector/ICValueFieldNavigation.m" "$inspector/ICContextMenu.m" \
  -o "$test_tmp/FontRowTests"
"$test_tmp/FontRowTests"
