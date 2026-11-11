// swift-tools-version: 5.10
import PackageDescription

// UI-free logic of the Run app: command resolution, aliases, path suggestions.
// Linked by Run.xcodeproj as a local package; unit tested with `swift test` from this folder.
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
