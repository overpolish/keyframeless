// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ControlGeometry",
    platforms: [.macOS(.v15)],
    products: [.library(name: "ControlGeometry", type: .static, targets: ["ControlGeometry"])],
    targets: [.target(
        name: "ControlGeometry",
        publicHeadersPath: "include",
        linkerSettings: [.linkedFramework("CoreGraphics")]
    )]
)
