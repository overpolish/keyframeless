#!/bin/sh
# Host actions, registration and the refresh clock against a host double.
# FxPlug's headers declare the protocols; nothing links FxPlug.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
sources="$root/PluginHost/Sources/PluginHost"
test_tmp=$(mktemp -d -t plugin-host)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
for suite in HostTests ClockTests; do
  xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
    -I "$sources/include" -I "$root/PluginHost/Tests" -F /Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks \
    -framework AppKit -framework Foundation -framework CoreMedia \
    "$root/PluginHost/Tests/$suite.m" "$root/PluginHost/Tests/TestHost.m" "$sources"/*.m \
    -o "$test_tmp/$suite"
  "$test_tmp/$suite"
done
