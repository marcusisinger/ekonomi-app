// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SalaryFeature",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "SalaryFeature", targets: ["SalaryFeature"])
    ],
    dependencies: [
        .package(path: "../EconomyKit")
    ],
    targets: [
        .target(name: "SalaryFeature", dependencies: ["EconomyKit"]),
        .testTarget(name: "SalaryFeatureTests", dependencies: ["SalaryFeature"])
    ]
)
