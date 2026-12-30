// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Akasha",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "Akasha", targets: ["Akasha"]),
        .executable(name: "akasha", targets: ["AkashaCommandLine"])
    ],
    targets: [
        .target(name: "SQLiteKit"),
        .target(name: "Akasha", dependencies: ["SQLiteKit"]),
        .executableTarget(name: "AkashaCommandLine", dependencies: ["Akasha"]),
        .testTarget(name: "SQLiteKitTests", dependencies: ["SQLiteKit"]),
        .testTarget(name: "AkashaTests", dependencies: ["Akasha", "SQLiteKit"])
    ]
)
