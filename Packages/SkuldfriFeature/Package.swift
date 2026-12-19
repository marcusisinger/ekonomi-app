// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SkuldfriFeature",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "SkuldfriFeature", targets: ["SkuldfriFeature"])
    ],
    dependencies: [
        .package(path: "../EconomyKit"),
        .package(path: "../SlidingRuler")
    ],
    targets: [
        .target(name: "SkuldfriFeature", dependencies: ["EconomyKit", "SlidingRuler"]),
        .testTarget(name: "SkuldfriFeatureTests", dependencies: ["SkuldfriFeature"])
    ]
)
