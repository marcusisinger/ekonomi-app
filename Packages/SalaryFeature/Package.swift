// swift-tools-version: 5.9
import PackageDescription

// UIKit-only UI deps used by the ported salary views; skipped on Linux so
// CI (which builds these packages headless) stays green.
var packages: [Package.Dependency] = [
    .package(path: "../EconomyKit"),
    .package(path: "../SlidingRuler")
]
#if !os(Linux)
packages += [
    .package(url: "https://github.com/ArnavMotwani/CircularProgressSwiftUI", from: "1.2.1"),
    .package(url: "https://github.com/youjinp/SwiftUIKit", branch: "master")
]
#endif

var targetDependencies: [Target.Dependency] = ["EconomyKit", "SlidingRuler"]
#if !os(Linux)
targetDependencies += ["CircularProgress", "SwiftUIKit"]
#endif

let package = Package(
    name: "SalaryFeature",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "SalaryFeature", targets: ["SalaryFeature"])
    ],
    dependencies: packages,
    targets: [
        .target(name: "SalaryFeature", dependencies: targetDependencies, resources: [
            .process("Resources")
        ]),
        .testTarget(name: "SalaryFeatureTests", dependencies: ["SalaryFeature"])
    ]
)