// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ViaVeredaCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "ViaVeredaCore", targets: ["ViaVeredaCore"]),
    ],
    dependencies: [],
    targets: [
        .target(
            name: "ViaVeredaCore",
            dependencies: [],
            path: "Sources"
        ),
        .testTarget(
            name: "ViaVeredaCoreTests",
            dependencies: ["ViaVeredaCore"],
            path: "Tests/ViaVeredaCoreTests"
        ),
        .testTarget(
            name: "ViaVeredaIntegrationTests",
            dependencies: ["ViaVeredaCore"],
            path: "Tests/ViaVeredaIntegrationTests"
        ),
    ]
)
