// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "WaylogueGeography",
    platforms: [
        .iOS("18.0")
    ],
    products: [
        .library(
            name: "WaylogueGeography",
            targets: ["WaylogueGeography"]
        )
    ],
    targets: [
        .target(
            name: "WaylogueGeography",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
