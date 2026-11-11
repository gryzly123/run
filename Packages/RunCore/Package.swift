// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "RunCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "RunCore", targets: ["RunCore"]),
    ],
    targets: [
        .target(name: "RunCore"),
        .testTarget(name: "RunCoreTests", dependencies: ["RunCore"]),
    ]
)
