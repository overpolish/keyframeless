// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CodeEditor",
    platforms: [.macOS(.v15)],
    products: [.library(name: "CodeEditor", type: .static, targets: ["CodeEditor"])],
    targets: [.target(
        name: "CodeEditor",
        publicHeadersPath: "include",
        cSettings: [.unsafeFlags(["-fobjc-arc"])],
        linkerSettings: [.linkedFramework("AppKit")]
    )]
)
