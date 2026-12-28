// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "MacNKeys",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "MacNKeys", targets: ["MacNKeys"]),
        .library(name: "MacNKeysCore", targets: ["MacNKeysCore"])
    ],
    targets: [
        .target(name: "MacNKeysCore"),
        .executableTarget(
            name: "MacNKeys",
            dependencies: ["MacNKeysCore"]
        ),
        .testTarget(
            name: "MacNKeysCoreTests",
            dependencies: ["MacNKeysCore"]
        ),
        .testTarget(
            name: "MacNKeysTests",
            dependencies: ["MacNKeys", "MacNKeysCore"]
        )
    ]
)
