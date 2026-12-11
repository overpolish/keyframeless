// swift-tools-version: 5.9
import PackageDescription

// The shaders in Shaders/ are not built here: a plugin includes them from its
// own .metal source so they compile into its default library.
let package = Package(
    name: "RenderSupport",
    platforms: [.macOS(.v13)],
    products: [.library(name: "RenderSupport", type: .static, targets: ["RenderSupport"])],
    targets: [.target(
        name: "RenderSupport",
        publicHeadersPath: "include",
        cSettings: [.unsafeFlags(["-fobjc-arc"])],
        linkerSettings: [.linkedFramework("Foundation"), .linkedFramework("Metal")]
    )]
)
