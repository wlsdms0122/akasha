// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Akasha",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "Akasha", targets: ["Akasha"])
    ],
    targets: [
        .target(name: "Akasha"),
        .testTarget(name: "AkashaTests", dependencies: ["Akasha"])
    ]
)
