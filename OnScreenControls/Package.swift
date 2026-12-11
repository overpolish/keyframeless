// swift-tools-version: 6.0
import PackageDescription

// FxPlug ships as an SDK outside the toolchain, so its headers come from their
// fixed install path; linking stays with the plugin, which already carries the
// framework. The shaders in Shaders/ are not built here: a plugin includes
// them from its own .metal source so they compile into its default library.
let package = Package(
    name: "OnScreenControls",
    platforms: [.macOS(.v15)],
    products: [.library(name: "OnScreenControls", type: .static, targets: ["OnScreenControls"])],
    dependencies: [.package(path: "../ControlGeometry"), .package(path: "../RenderSupport")],
    targets: [.target(
        name: "OnScreenControls",
        dependencies: ["ControlGeometry", "RenderSupport"],
        publicHeadersPath: "include",
        cSettings: [.unsafeFlags(["-fobjc-arc", "-F", "/Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks"])],
        linkerSettings: [.linkedFramework("AppKit"), .linkedFramework("CoreMedia"), .linkedFramework("Metal")]
    )]
)
