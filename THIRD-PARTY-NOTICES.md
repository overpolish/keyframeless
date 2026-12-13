# Third-Party Notices

The plugins and shared packages use Apple frameworks and the source in this repository. FxPlug and PluginManager are supplied with Apple’s FxPlug SDK.

glslang, SPIRV-Cross and the Liquid Glass UI lens are part of the current build; the other notices below are retained for the archived Shader and Mirage products in `Legacy/`, which are not. Add attribution and license terms here when incorporating additional third-party software.

---

## Liquid Glass UI (Bilal Abdullah Gürşen)

Text's Liquid Glass layer (`Text/Text/Plugin/Resources/Shaders/liquidGlass.glsl`) adapts the lens of the glass controls in **bilalgursen/liquid-glass**: the rim's height profile, the band the refraction and frost follow, the dispersion, the rim light and the inner shading.

- Source: https://github.com/bilalgursen/liquid-glass
- Copyright (c) 2026 Bilal Abdullah Gürşen
- Licensed under the MIT License.

**Modifications:** ported from its WebGL lens shader (`src/components/liquid-glass/controls/glass/runtime.ts`) to a Text layer: a letter's signed distance takes the place of a rounded box's, the light comes from a chosen angle, colour is darkened in linear light where the original darkened sRGB, and the pointer light, magnification and top reflection are left out.

```
MIT License

Copyright (c) 2026 Bilal Abdullah Gürşen

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## glslang (Khronos Group)

Text compiles Shadertoy-style GLSL layers at runtime through the ShaderSupport package. GLSL is parsed and lowered to SPIR-V by **KhronosGroup/glslang**, vendored as a git submodule (`ThirdParty/glslang`, pinned to tag `16.3.0`) and linked as a static library into the Text XPC service. The archived Shader and Mirage products in `Legacy/` used it the same way.

- Source: https://github.com/KhronosGroup/glslang
- Copyright (c) The Khronos Group Inc., NVIDIA, Google, LunarG, ARM, and others.
- Licensed under a permissive mix of 3-Clause BSD, 2-Clause BSD, MIT, and
Apache-2.0 (glslang uses its own preprocessor, so the optional GPL-licensed Bison grammar skeleton is not built or shipped).

**Modifications:** none to the library source. It is built with `ENABLE_OPT=OFF` and `ENABLE_HLSL=OFF` and called through its public C interface. The complete, unmodified license text is reproduced in `ThirdParty/glslang/LICENSE.txt`.

---

## SPIRV-Cross (Khronos Group)

ShaderSupport transpiles the SPIR-V produced by glslang into Metal Shading Language using **KhronosGroup/SPIRV-Cross**, vendored as a git submodule (`ThirdParty/SPIRV-Cross`, pinned to tag `vulkan-sdk-1.4.350.0`) and linked as a static library into the Text XPC service.

- Source: https://github.com/KhronosGroup/SPIRV-Cross
- Copyright (c) 2015-2021 Arm Limited and contributors.
- Licensed under the Apache License, Version 2.0.

**Modifications:** none to the library source. It is called through its public C API (`spirv_cross_c.h`) with the MSL backend. The complete, unmodified license text is reproduced in `ThirdParty/SPIRV-Cross/LICENSE` (Apache-2.0, the same text already reproduced above for other Apache-2.0 components).

---

## OpenColorIO Config ACES (Academy Software Foundation)

Mirage Color Transform incorporates camera transfer-curve parameters and gamut matrices from **AcademySoftwareFoundation/OpenColorIO-Config-ACES**, release `v4.0.0`.

- Source: https://github.com/AcademySoftwareFoundation/OpenColorIO-Config-ACES
- Copyright Contributors to the OpenColorIO Project.
- Licensed under the 3-Clause BSD License.

**Modifications:** the relevant CLF parameters and matrices are represented as GLSL functions in Mirage's built-in Color Transform shader; the Python package and CLF files are not shipped.

Copyright Contributors to the OpenColorIO Project.

Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met:

- Redistributions of source code must retain the above copyright notice, this list of conditions and the following disclaimer.
- Redistributions in binary form must reproduce the above copyright notice, this list of conditions and the following disclaimer in the documentation and/or other materials provided with the distribution.
- Neither the name of the copyright holder nor the names of its contributors may be used to endorse or promote products derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

---

## Colour (colour-science.org)

Mirage Color Transform's Fujifilm F-Log / F-Log2 and Nikon N-Log curve coefficients are the vendor-published values; **colour-science/colour** was used as an independent cross-check of those coefficients, because the OpenColorIO ACES config above does not carry those two curves.

- Source: https://github.com/colour-science/colour
- Copyright 2013 Colour Developers.
- Licensed under the 3-Clause BSD License (the same text reproduced above).

**Modifications:** none. No Colour code is shipped or linked; only the published curve coefficients are transcribed as GLSL, and the remaining display transfer functions (sRGB, BT.1886, BT.2100 HLG, SMPTE ST 2084) come from those standards directly.
