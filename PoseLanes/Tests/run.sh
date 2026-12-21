#!/bin/sh
# The slots against a host double, compiled against the FxPlug SDK headers;
# nothing links FxPlug.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
sources="$root/PoseLanes/Sources/PoseLanes"
timing="$root/MotionTiming/Sources/MotionTiming"
sdk=/Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks
test_tmp=$(mktemp -d -t poselanes-tests)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
printf 'module MotionTiming { umbrella header "%s/include/MotionTiming.h" export * }\n' "$timing" > "$test_tmp/MotionTiming.modulemap"
printf 'module PoseLanes { umbrella header "%s/include/PoseLanes.h" export * }\n' "$sources" > "$test_tmp/PoseLanes.modulemap"
xcrun clang -std=c17 -Wall -Wextra -Werror -fsanitize=address,undefined -I "$timing/include" \
  -c "$timing/MotionTiming.c" -o "$test_tmp/MotionTiming.o"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wsign-compare -fsanitize=address,undefined \
  -I "$sources/include" -fmodule-map-file="$test_tmp/PoseLanes.modulemap" \
  -I "$timing/include" -fmodule-map-file="$test_tmp/MotionTiming.modulemap" \
  -I "$sources" -I "$root/PoseLanes/Tests" -F "$sdk" \
  -framework AppKit -framework Foundation -framework CoreMedia \
  "$root/PoseLanes/Tests/SlotTests.m" "$root/PoseLanes/Tests/SlotHost.m" "$sources"/*.m "$test_tmp/MotionTiming.o" \
  -o "$test_tmp/SlotTests"
"$test_tmp/SlotTests"
