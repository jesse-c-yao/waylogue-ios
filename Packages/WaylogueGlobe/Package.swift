// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "WaylogueGlobe",
    platforms: [
        .iOS("18.0")
    ],
    products: [
        .library(
            name: "WaylogueGlobe",
            targets: ["WaylogueGlobe"]
        )
    ],
    targets: [
        .target(
            name: "WaylogueGlobe",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
