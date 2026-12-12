#!/bin/sh
# Type into the editor in a window off screen: colours, completion,
# indentation, reported edits and errors.
set -eu
package=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sources="$package/Sources/CodeEditor"
test_tmp=$(mktemp -d -t code-editor)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
xcrun clang -fobjc-arc -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
  -I "$sources/include" -I "$sources" -framework AppKit \
  "$package/Tests/CodeEditorTests.m" "$sources"/*.m -o "$test_tmp/CodeEditorTests"
"$test_tmp/CodeEditorTests"
