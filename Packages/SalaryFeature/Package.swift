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
        .package(path: "../SlidingRuler"),
        // UIKit-only UI deps used by the ported salary views; skipped on Linux
        // so CI (which builds these packages headless) stays green.
#if !os(Linux)
        .package(url: "https://github.com/ArnavMotwani/CircularProgressSwiftUI", from: "1.2.1"),
        .package(url: "https://github.com/youjinp/SwiftUIKit", branch: "master")
#endif
    ],
    targets: [
        .target(name: "SalaryFeature", dependencies: [
            "EconomyKit",
            "SlidingRuler"
#if !os(Linux)
            , "CircularProgress", "SwiftUIKit"
#endif
        ], resources: [
            .process("Resources")
        ]),
        .testTarget(name: "SalaryFeatureTests", dependencies: ["SalaryFeature"])
    ]
)
