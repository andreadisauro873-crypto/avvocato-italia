// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LexCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LexCore", targets: ["LexCore"]),
    ],
    targets: [
        .target(name: "LexCore"),
        .testTarget(name: "LexCoreTests", dependencies: ["LexCore"], resources: [.copy("Firme")]),
    ]
)
