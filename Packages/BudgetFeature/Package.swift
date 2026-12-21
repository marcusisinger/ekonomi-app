// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BudgetFeature",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "BudgetFeature", targets: ["BudgetFeature"])
    ],
    dependencies: [
        .package(path: "../EconomyKit")
    ],
    targets: [
        .target(name: "BudgetFeature", dependencies: ["EconomyKit"]),
        .testTarget(name: "BudgetFeatureTests", dependencies: ["BudgetFeature"], resources: [.process("Fixtures")])
    ]
)
