#!/usr/bin/env bash
# Builds glslang and SPIRV-Cross as static libraries and merges them into one
# archive with the headers ShaderSupport compiles against:
#   ThirdParty/build/lib/libshadertranspiler.a
#   ThirdParty/build/include/{glslang,spirv_cross}/...
# Needs CMake and Ninja. Run it once after checking out the submodules, and
# again when their pinned versions change.
#
# Usage: ThirdParty/build-transpiler.sh [arm64|x86_64|universal]   (default: universal)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
case "${1:-universal}" in
  arm64) ARCHS="arm64" ;;
  x86_64) ARCHS="x86_64" ;;
  universal) ARCHS="arm64;x86_64" ;;
  *) echo "unknown architecture '$1' (arm64, x86_64 or universal)" >&2; exit 1 ;;
esac

BUILD="$HERE/build"
rm -rf "$BUILD"
mkdir -p "$BUILD/lib" "$BUILD/include"
COMMON=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES="$ARCHS" -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0
  -DBUILD_SHARED_LIBS=OFF)

# The optimizer and HLSL front end are not needed to turn GLSL into SPIR-V.
cmake -S "$HERE/glslang" -B "$BUILD/glslang" "${COMMON[@]}" -DENABLE_OPT=OFF -DENABLE_HLSL=OFF \
  -DENABLE_GLSLANG_BINARIES=OFF -DGLSLANG_TESTS=OFF -DGLSLANG_ENABLE_INSTALL=OFF -DBUILD_TESTING=OFF
cmake --build "$BUILD/glslang"

# Only the C API and the MSL back end, which it reaches through the GLSL one.
cmake -S "$HERE/SPIRV-Cross" -B "$BUILD/spirv-cross" "${COMMON[@]}" -DSPIRV_CROSS_STATIC=ON \
  -DSPIRV_CROSS_SHARED=OFF -DSPIRV_CROSS_CLI=OFF -DSPIRV_CROSS_ENABLE_TESTS=OFF -DSPIRV_CROSS_ENABLE_C_API=ON \
  -DSPIRV_CROSS_ENABLE_GLSL=ON -DSPIRV_CROSS_ENABLE_MSL=ON -DSPIRV_CROSS_ENABLE_HLSL=OFF \
  -DSPIRV_CROSS_ENABLE_CPP=OFF -DSPIRV_CROSS_ENABLE_REFLECT=OFF -DSPIRV_CROSS_ENABLE_UTIL=ON
cmake --build "$BUILD/spirv-cross"

ARCHIVES=()
while IFS= read -r archive; do ARCHIVES+=("$archive"); done < <(find "$BUILD/glslang" "$BUILD/spirv-cross" -name '*.a')
libtool -static -o "$BUILD/lib/libshadertranspiler.a" "${ARCHIVES[@]}"

mkdir -p "$BUILD/include/glslang" "$BUILD/include/spirv_cross"
cp -R "$HERE/glslang/glslang/Include" "$HERE/glslang/glslang/Public" "$BUILD/include/glslang/"
cp -R "$HERE/glslang/SPIRV" "$BUILD/include/glslang/SPIRV"
cp "$HERE/SPIRV-Cross/spirv_cross_c.h" "$HERE/SPIRV-Cross/spirv.h" "$BUILD/include/spirv_cross/"
lipo -info "$BUILD/lib/libshadertranspiler.a"
