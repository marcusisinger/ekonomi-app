// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SalaryFeature",
    // macOS 14 so `swift test` on a Mac can build/run (see EconomyKit).
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SalaryFeature", targets: ["SalaryFeature"])
    ],
    dependencies: [
        .package(path: "../EconomyKit"),
        .package(path: "../SlidingRuler"),
        // Vendored single-file ring component (ArnavMotwani/CircularProgressSwiftUI v1.2.2).
        // Local package on purpose: Xcode does not resolve remote deps declared
        // inside local package manifests.
        .package(path: "../CircularProgress")
    ],
    targets: [
        .target(name: "SalaryFeature", dependencies: [
            "EconomyKit",
            "SlidingRuler",
            "CircularProgress"
        ], resources: [
            .process("Resources")
        ]),
        .testTarget(name: "SalaryFeatureTests", dependencies: ["SalaryFeature"])
    ]
)