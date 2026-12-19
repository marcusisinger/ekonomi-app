// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SalaryFeature",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "SalaryFeature", targets: ["SalaryFeature"])
    ],
    dependencies: [
        .package(path: "../EconomyKit"),
        .package(path: "../SlidingRuler")
    ],
    targets: [
        .target(name: "SalaryFeature", dependencies: ["EconomyKit", "SlidingRuler"], resources: [
            .process("Resources")
        ]),
        .testTarget(name: "SalaryFeatureTests", dependencies: ["SalaryFeature"])
    ]
)
