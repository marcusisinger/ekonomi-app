// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SlidingRuler",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SlidingRuler", targets: ["SlidingRuler"])
    ],
    targets: [
        .target(name: "SlidingRuler")
    ]
)
