// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Balss",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "balss", targets: ["parrot"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.3.0"),
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", from: "0.9.0"),
    ],
    targets: [
        .executableTarget(
            name: "parrot",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "WhisperKit", package: "WhisperKit"),
            ]
        ),
        .testTarget(
            name: "parrotTests",
            dependencies: ["parrot"]
        ),
    ]
)
