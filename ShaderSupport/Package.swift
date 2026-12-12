// swift-tools-version: 6.0
import PackageDescription

// The transpiler links glslang and SPIRV-Cross from ThirdParty/build, which
// ThirdParty/build-transpiler.sh produces.
let thirdParty = Context.packageDirectory + "/../ThirdParty/build"

let package = Package(
    name: "ShaderSupport",
    platforms: [.macOS(.v15)],
    products: [.library(name: "ShaderSupport", type: .static, targets: ["ShaderSupport"])],
    targets: [.target(
        name: "ShaderSupport",
        publicHeadersPath: "include",
        cSettings: [.unsafeFlags(["-fobjc-arc", "-I" + thirdParty + "/include"])],
        cxxSettings: [.unsafeFlags(["-fobjc-arc", "-I" + thirdParty + "/include"])],
        linkerSettings: [
            .linkedFramework("Foundation"), .linkedFramework("Metal"), .linkedLibrary("c++"),
            .unsafeFlags(["-L" + thirdParty + "/lib", "-lshadertranspiler"]),
        ]
    )],
    cxxLanguageStandard: .cxx17
)
