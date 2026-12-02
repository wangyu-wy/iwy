// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "SyncKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [
        .library(name: "SyncKit", targets: ["SyncKit"])
    ],
    dependencies: [
        .package(path: "../HealthCore")
    ],
    targets: [
        .target(name: "SyncKit", dependencies: ["HealthCore"]),
        .testTarget(name: "SyncKitTests", dependencies: ["SyncKit"])
    ]
)
