// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ViaVeredaUI",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "ViaVeredaUI", targets: ["ViaVeredaUI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/nalexn/ViewInspector", from: "0.10.0")
    ],
    targets: [
        .target(
            name: "ViaVeredaUI",
            dependencies: [],
            path: "Sources"
        ),
        .testTarget(
            name: "ViaVeredaUITests",
            dependencies: [
                "ViaVeredaUI",
                "ViewInspector"
            ],
            path: "Tests"
        ),
    ]
)
