// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ControlGeometry",
    platforms: [.macOS(.v13)],
    products: [.library(name: "ControlGeometry", type: .static, targets: ["ControlGeometry"])],
    targets: [.target(
        name: "ControlGeometry",
        publicHeadersPath: "include",
        linkerSettings: [.linkedFramework("CoreGraphics")]
    )]
)
