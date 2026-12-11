// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "InspectorControls",
    platforms: [.macOS(.v15)],
    products: [.library(name: "InspectorControls", type: .static, targets: ["InspectorControls"])],
    targets: [.target(
        name: "InspectorControls",
        publicHeadersPath: "include",
        cSettings: [.unsafeFlags(["-fobjc-arc"])],
        linkerSettings: [.linkedFramework("AppKit"), .linkedFramework("CoreGraphics")]
    )]
)
