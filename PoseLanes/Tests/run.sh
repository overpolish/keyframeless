#!/bin/sh
# The slots against a host double, compiled against the FxPlug SDK headers;
# nothing links FxPlug.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
sources="$root/PoseLanes/Sources/PoseLanes"
timing="$root/MotionTiming/Sources/MotionTiming"
inspector="$root/InspectorControls/Sources/InspectorControls"
sdk=/Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks
test_tmp=$(mktemp -d -t poselanes-tests)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
printf 'module MotionTiming { umbrella header "%s/include/MotionTiming.h" export * }\n' "$timing" > "$test_tmp/MotionTiming.modulemap"
printf 'module InspectorControls { umbrella header "%s/include/InspectorControls.h" export * }\n' "$inspector" > "$test_tmp/InspectorControls.modulemap"
printf 'module PoseLanes { umbrella header "%s/include/PoseLanes.h" export * }\n' "$sources" > "$test_tmp/PoseLanes.modulemap"
xcrun clang -std=c17 -Wall -Wextra -Werror -fsanitize=address,undefined -I "$timing/include" \
  -c "$timing/MotionTiming.c" -o "$test_tmp/MotionTiming.o"
# Each suite with what it needs besides the package: the slots a host double.
for suite in SlotTests:SlotHost.m MenuTests: StripTests:; do
  name=${suite%%:*}
  extra=${suite#*:}
  xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wsign-compare -fsanitize=address,undefined \
    -I "$sources/include" -fmodule-map-file="$test_tmp/PoseLanes.modulemap" \
    -I "$timing/include" -fmodule-map-file="$test_tmp/MotionTiming.modulemap" \
    -I "$inspector/include" -fmodule-map-file="$test_tmp/InspectorControls.modulemap" \
    -I "$sources" -I "$root/PoseLanes/Tests" -F "$sdk" \
    -framework AppKit -framework Foundation -framework CoreMedia -framework QuartzCore \
    "$root/PoseLanes/Tests/$name.m" ${extra:+"$root/PoseLanes/Tests/$extra"} "$sources"/*.m "$inspector"/*.m "$test_tmp/MotionTiming.o" \
    -o "$test_tmp/$name"
  "$test_tmp/$name"
done
