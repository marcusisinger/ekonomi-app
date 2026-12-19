// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CircularProgress",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "CircularProgress", targets: ["CircularProgress"])
    ],
    targets: [
        .target(name: "CircularProgress")
    ]
)
