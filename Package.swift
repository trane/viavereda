// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Via Vereda",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "ViaVeredaCore", targets: ["ViaVeredaCore"]),
    ],
    targets: [
        .target(
            name: "ViaVeredaCore",
            path: "Sources/ViaVeredaCore"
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
