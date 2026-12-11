// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WrapperApplication",
    platforms: [.macOS(.v13)],
    products: [.library(name: "WrapperApplication", type: .static, targets: ["WrapperApplication"])],
    targets: [.target(
        name: "WrapperApplication",
        publicHeadersPath: "include",
        cSettings: [.unsafeFlags(["-fobjc-arc"])],
        linkerSettings: [.linkedFramework("AppKit")]
    )]
)
