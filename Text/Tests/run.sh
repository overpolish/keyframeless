#!/bin/sh
# Lay text out and draw it for whole frames and for tiles, without a host or a GPU.
# FxPlug's headers declare the state's parameter reads; nothing links FxPlug.
set -eu
plugin=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sources="$plugin/Text/Plugin"
test_tmp=$(mktemp -d -t text-layout)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
sdk=/Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks
inspector="$plugin/../InspectorControls/Sources/InspectorControls"
host="$plugin/../PluginHost/Sources/PluginHost"
render="$plugin/../RenderSupport/Sources/RenderSupport"
# Plug-in sources import these packages as modules, so each gets a module map.
for package in InspectorControls:"$inspector" PluginHost:"$host" RenderSupport:"$render"; do
  printf 'module %s { umbrella header "%s/include/%s.h" export * }\n' "${package%%:*}" "${package#*:}" "${package%%:*}" \
    > "$test_tmp/${package%%:*}.modulemap"
done
modules="-I $inspector/include -fmodule-map-file=$test_tmp/InspectorControls.modulemap
  -I $host/include -fmodule-map-file=$test_tmp/PluginHost.modulemap
  -I $render/include -fmodule-map-file=$test_tmp/RenderSupport.modulemap"
font_row_sources="$inspector/ICFontRow.m $inspector/ICFontCatalog.m $inspector/ICPopUpButton.m $inspector/ICInspectorRow.m
  $inspector/InspectorTokens.m $inspector/ICValueTextField.m $inspector/ICValueFieldEditor.m
  $inspector/ICValueTextField+Scrub.m $inspector/ICValueFieldNavigation.m $inspector/ICContextMenu.m"

# The parameter registration as JSON for scripts/motion-template.py, built from
# the plug-in's own sources. It links FxPlug for its error domain, so it runs
# against the framework Apple installs.
if [ "${KF_TEST_SUITES:-}" = ParameterExport ]; then
  # shellcheck disable=SC2086
  xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter \
    -I "$sources/Core" -I "$sources/Layout" -I "$sources/Render" -I "$sources/Inspector" -F "$sdk" $modules \
    -framework AppKit -framework Foundation -framework CoreText -framework CoreGraphics -framework CoreMedia \
    -framework Metal -framework FxPlug \
    "$plugin/Tests/ParameterExport.m" "$sources/Core/TextPlugin.m" "$sources/Core/TextState.m" \
    "$sources/Render/TextRenderer.m" "$sources/Render/TextRaster.m" "$sources/Layout/TextLayout.m" \
    "$sources/Layout/TextStyle.m" "$sources/Inspector/TextFontRow.m" "$host"/*.m "$render/RSMetal.m" "$render/RSMask.m" \
    $font_row_sources -o "$test_tmp/ParameterExport"
  DYLD_FRAMEWORK_PATH=/Library/Developer/Frameworks "$test_tmp/ParameterExport" "$1"
  exit 0
fi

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

# The Font row against a host double, built with the packages it uses.
# shellcheck disable=SC2086
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
  -I "$sources/Core" -I "$sources/Inspector" -F "$sdk" $modules \
  -framework AppKit -framework Foundation -framework CoreMedia \
  "$plugin/Tests/FontRowTests.m" "$sources/Inspector/TextFontRow.m" "$host"/*.m $font_row_sources \
  -o "$test_tmp/FontRowTests"
"$test_tmp/FontRowTests"
