// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ForceGraph",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "ForceGraph",
            targets: ["ForceGraph"]
        ),
        .executable(
            name: "ForceGraphLab",
            targets: ["ForceGraphLab"]
        )
    ],
    targets: [
        .target(
            name: "ForceGraph"
        ),
        .executableTarget(
            name: "ForceGraphLab",
            dependencies: ["ForceGraph"],
            resources: [
                .copy("Resources/genres.json")
            ]
        ),
        .testTarget(
            name: "ForceGraphTests",
            dependencies: ["ForceGraph"],
            resources: [
                .copy("Resources/genres.json")
            ]
        )
    ]
)
