// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "irk",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "IRKCore"),
        .executableTarget(name: "irk", dependencies: ["IRKCore"]),
        .testTarget(name: "IRKCoreTests", dependencies: ["IRKCore"]),
    ]
)
