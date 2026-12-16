// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AppleSigner",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SignerCore"),
        .executableTarget(name: "AppleSigner", dependencies: ["SignerCore"]),
        .testTarget(name: "SignerCoreTests", dependencies: ["SignerCore"]),
    ]
)
