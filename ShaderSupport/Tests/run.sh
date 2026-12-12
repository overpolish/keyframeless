#!/bin/sh
# Read directives, transpile shaders through glslang and SPIRV-Cross, and draw
# them on the GPU. Builds the third-party transpiler first if it is missing.
set -eu
package=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sources="$package/Sources/ShaderSupport"
third_party="$package/../ThirdParty"
[ -f "$third_party/build/lib/libshadertranspiler.a" ] || "$third_party/build-transpiler.sh"
test_tmp=$(mktemp -d -t shader-support)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
flags="-fobjc-arc -Wall -Wextra -Werror -fsanitize=address,undefined -I $sources/include -I $sources -I $third_party/build/include"
# shellcheck disable=SC2086
xcrun clang++ -std=c++17 $flags -c "$sources/SSTranspiler.mm" -o "$test_tmp/SSTranspiler.o"
# shellcheck disable=SC2086
xcrun clang $flags -framework Foundation -framework Metal \
  "$package/Tests/ShaderSupportTests.m" "$sources/SSDirectives.m" "$sources/SSShader.m" "$sources/SSPipelines.m" \
  "$test_tmp/SSTranspiler.o" -L "$third_party/build/lib" -lshadertranspiler -lc++ -o "$test_tmp/ShaderSupportTests"
"$test_tmp/ShaderSupportTests"
