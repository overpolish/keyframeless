#!/bin/sh
# The control base class against a host double, and its shaders on the GPU.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
package="$root/OnScreenControls"
sources="$package/Sources/OnScreenControls"
geometry="$root/ControlGeometry/Sources/ControlGeometry"
render="$root/RenderSupport/Sources/RenderSupport"
test_tmp=$(mktemp -d -t on-screen-controls)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
sanitize="-fsanitize=address,undefined"
includes="-I $sources -I $sources/include -I $geometry/include -I $render/include -F /Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks"

# FxPlug itself is not linked: the control only declares its protocols and
# never touches an image outside drawOSC, which the GPU suite covers.
for suite in ControlTests EditingTests; do
  xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror $sanitize $includes \
    -framework Foundation -framework AppKit -framework CoreMedia -framework Metal \
    "$package/Tests/$suite.m" "$package/Tests/TestControl.m" "$sources/OSCControl.m" "$sources/OSCControl+Layout.m" \
    "$sources/OSCControl+Drawing.m" "$sources/OSCDrawing.m" "$geometry/ControlGeometry.c" "$render/RSMetal.m" \
    -o "$test_tmp/$suite"
  "$test_tmp/$suite"
done

xcrun -sdk macosx metal -I "$sources/include" -c "$package/Shaders/OnScreenControls.metal" -o "$test_tmp/OnScreenControls.air"
xcrun -sdk macosx metallib "$test_tmp/OnScreenControls.air" -o "$test_tmp/OnScreenControls.metallib"
xcrun clang -fobjc-arc -Wall -Wextra -Werror $sanitize $includes -framework Foundation -framework CoreGraphics -framework Metal \
  "$package/Tests/ShaderTests.m" "$sources/OSCDrawing.m" "$geometry/ControlGeometry.c" "$render/RSMetal.m" \
  -o "$test_tmp/ShaderTests"
"$test_tmp/ShaderTests" "$test_tmp/OnScreenControls.metallib"
