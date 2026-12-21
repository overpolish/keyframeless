// swift-tools-version: 6.0
import PackageDescription

// FxPlug ships as an SDK outside the toolchain, so its headers come from their
// fixed install path; linking stays with the plugin, which already carries the
// framework.
let package = Package(
    name: "PoseLanes",
    platforms: [.macOS(.v15)],
    products: [.library(name: "PoseLanes", type: .static, targets: ["PoseLanes"])],
    dependencies: [.package(path: "../MotionTiming"), .package(path: "../InspectorControls")],
    targets: [.target(
        name: "PoseLanes",
        dependencies: ["MotionTiming", "InspectorControls"],
        publicHeadersPath: "include",
        cSettings: [.unsafeFlags(["-fobjc-arc", "-F", "/Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks"])],
        linkerSettings: [.linkedFramework("AppKit"), .linkedFramework("CoreMedia")]
    )]
)
