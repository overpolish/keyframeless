#!/bin/sh
# Control geometry on its own: no host, no GPU.
set -eu
package=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sources="$package/Sources/ControlGeometry"
test_tmp=$(mktemp -d -t control-geometry)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
xcrun clang -Wall -Wextra -Werror -fsanitize=address,undefined -I "$sources/include" -framework CoreGraphics \
  "$package/Tests/ControlGeometryTests.c" "$sources/ControlGeometry.c" -o "$test_tmp/ControlGeometryTests"
"$test_tmp/ControlGeometryTests"
