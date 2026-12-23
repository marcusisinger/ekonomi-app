// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SkuldfriFeature",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SkuldfriFeature", targets: ["SkuldfriFeature"])
    ],
    dependencies: [
        .package(path: "../EconomyKit"),
        .package(path: "../SlidingRuler")
    ],
    targets: [
        .target(name: "SkuldfriCore", dependencies: ["EconomyKit"]),
        .target(name: "SkuldfriFeature", dependencies: ["SkuldfriCore", "EconomyKit", "SlidingRuler"]),
        .testTarget(name: "SkuldfriCoreTests", dependencies: ["SkuldfriCore"])
    ]
)
