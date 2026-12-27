// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OverviewFeature",
    // See EconomyKit: macOS 14 so `swift test` on a Mac can build/run.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OverviewFeature", targets: ["OverviewFeature"])
    ],
    dependencies: [
        .package(path: "../EconomyKit"),
        .package(path: "../BudgetFeature")
    ],
    targets: [
        .target(name: "OverviewFeature", dependencies: ["EconomyKit", "BudgetFeature"]),
        .testTarget(name: "OverviewFeatureTests", dependencies: ["OverviewFeature"])
    ]
)
