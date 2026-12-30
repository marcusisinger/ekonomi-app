// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BudgetFeature",
    // See EconomyKit: macOS 14 so `swift test` on a Mac can build/run.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BudgetFeature", targets: ["BudgetFeature"])
    ],
    dependencies: [
        .package(path: "../EconomyKit"),
        .package(path: "../SkuldfriFeature")
    ],
    targets: [
        .target(name: "BudgetFeature", dependencies: [
            "EconomyKit",
            .product(name: "SkuldfriCore", package: "skuldfrifeature")
        ]),
        .testTarget(name: "BudgetFeatureTests", dependencies: ["BudgetFeature"], resources: [.process("Fixtures")])
    ]
)
