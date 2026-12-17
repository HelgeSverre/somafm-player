// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SomaFM",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "SomaFM"),
        .testTarget(name: "SomaFMTests", dependencies: ["SomaFM"]),
    ]
)
