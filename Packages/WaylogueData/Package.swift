// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "WaylogueData",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "WaylogueData",
            targets: ["WaylogueData"]
        )
    ],
    targets: [
        .target(
            name: "WaylogueData"
        ),
        .testTarget(
            name: "WaylogueDataTests",
            dependencies: ["WaylogueData"]
        )
    ]
)
