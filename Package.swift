// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "autorun",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "RunCore", targets: ["RunCore"]),
    ],
    targets: [
        .target(
            name: "RunCore",
            path: "Sources/RunCore"
        ),
        .executableTarget(
            name: "autorun",
            dependencies: ["RunCore"],
            path: "Sources",
            exclude: ["RunCore"],
            linkerSettings: [
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "RunCoreTests",
            dependencies: ["RunCore"],
            path: "Tests/RunCoreTests"
        ),
    ]
)
