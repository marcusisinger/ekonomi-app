// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SkuldfriFeature",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "SkuldfriFeature", targets: ["SkuldfriFeature"])
    ],
    dependencies: [
        .package(path: "../EconomyKit")
    ],
    targets: [
        .target(name: "SkuldfriFeature", dependencies: ["EconomyKit"]),
        .testTarget(name: "SkuldfriFeatureTests", dependencies: ["SkuldfriFeature"])
    ]
)
