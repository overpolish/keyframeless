#!/bin/sh
# Exercise the wrapper application's installation model, which decides what the
# uninstaller removes and what it has to ask for privileges to remove.
set -eu
package=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sources="$package/Sources/WrapperApplication"
test_tmp=$(mktemp -d -t wrapper-uninstall)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
xcrun clang -fobjc-arc -Wall -Wextra -Werror -fsanitize=address,undefined \
  -I "$sources/include" -framework Foundation \
  "$package/Tests/UninstallTests.m" "$sources/KFInstallation.m" "$sources/KFUninstaller.m" \
  -o "$test_tmp/UninstallTests"
"$test_tmp/UninstallTests"
