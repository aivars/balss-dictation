// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Balss",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "BalssCore", targets: ["BalssCore"]),
        .executable(name: "balss", targets: ["BalssCommunity"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.3.0"),
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", from: "0.9.0"),
    ],
    targets: [
        .target(
            name: "BalssCore",
            dependencies: [
                .product(name: "WhisperKit", package: "WhisperKit"),
            ]
        ),
        .executableTarget(
            name: "BalssCommunity",
            dependencies: [
                "BalssCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "WhisperKit", package: "WhisperKit"),
            ]
        ),
        .testTarget(
            name: "BalssCoreTests",
            dependencies: [
                "BalssCore",
                .product(name: "WhisperKit", package: "WhisperKit"),
            ]
        ),
        .testTarget(
            name: "BalssCommunityTests",
            dependencies: [
                "BalssCore",
                "BalssCommunity",
            ]
        ),
    ]
)
