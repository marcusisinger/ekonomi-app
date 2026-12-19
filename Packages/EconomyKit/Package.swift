// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "EconomyKit",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "EconomyKit", targets: ["EconomyKit"])
    ],
    targets: [
        .target(name: "EconomyKit"),
        .testTarget(name: "EconomyKitTests", dependencies: ["EconomyKit"])
    ]
)
