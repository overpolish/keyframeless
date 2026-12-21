#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
binary=$(mktemp -t motion-timing-tests)
trap 'rm -f "$binary"' EXIT
for suite in TimingTests MotionTests; do
    xcrun clang -std=c17 -Wall -Wextra -Werror -fsanitize=address,undefined \
        -I "$root/Sources/MotionTiming/include" \
        "$root/Sources/MotionTiming/MotionTiming.c" "$root/Tests/$suite.c" \
        -o "$binary"
    "$binary"
done
