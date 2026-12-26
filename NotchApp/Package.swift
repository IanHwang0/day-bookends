// swift-tools-version:5.9
//
// JihuNotch: the notch app that hosts features as modules.
//
// - NotchCore: pure logic (screen geometry, hover state machine). Unit tested.
// - NotchShell: the panels, views and settings around it.
// - JihuNotch: the app entry point.
//
// No third-party code: the only dependency is the local DayBookends package.

import PackageDescription

let package = Package(
    name: "NotchApp",
    defaultLocalization: "ko",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "JihuNotch", targets: ["JihuNotch"]),
    ],
    dependencies: [
        .package(path: "../DayBookends"),
    ],
    targets: [
        .target(name: "NotchCore"),
        .target(
            name: "NotchShell",
            dependencies: ["NotchCore", .product(name: "DayBookends", package: "DayBookends")]
        ),
        .executableTarget(name: "JihuNotch", dependencies: ["NotchShell"]),
        .testTarget(name: "NotchCoreTests", dependencies: ["NotchCore"]),
        .testTarget(name: "NotchShellTests", dependencies: ["NotchShell"]),
    ]
)
