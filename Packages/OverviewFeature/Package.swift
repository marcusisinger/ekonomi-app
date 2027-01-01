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
        .package(path: "../BudgetFeature"),
        .package(path: "../SalaryFeature"),
        .package(path: "../SkuldfriFeature")
    ],
    targets: [
        .target(name: "OverviewFeature", dependencies: [
            "EconomyKit",
            "BudgetFeature",
            .product(name: "SalaryFeature", package: "salaryfeature"),
            .product(name: "SkuldfriCore", package: "skuldfrifeature")
        ]),
        .testTarget(name: "OverviewFeatureTests", dependencies: ["OverviewFeature"])
    ]
)
