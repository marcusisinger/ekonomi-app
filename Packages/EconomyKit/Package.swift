// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "EconomyKit",
    // macOS floor is 14: InfoButton uses presentationCompactAdaptation
    // (macOS 13.3+). Without a macOS platform, `swift test` on a Mac builds
    // for macOS 12 and fails before any test runs.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "EconomyKit", targets: ["EconomyKit"])
    ],
    targets: [
        .target(name: "EconomyKit"),
        .testTarget(name: "EconomyKitTests", dependencies: ["EconomyKit"])
    ]
)
