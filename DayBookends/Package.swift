// swift-tools-version:5.9
//
// Day Bookends: a morning greeting on the first unlock of the day and a spoken
// "good night" that puts the Mac to sleep. Built as a module for the notch app.
//
// Targets
// - DayBookendsCore: pure Foundation logic (first-unlock rule, sleep-phrase
//   matching, SVG path parsing, launch plan). Fully unit tested.
// - DayBookends: the AppKit/SwiftUI layer (overlay windows, lettering,
//   chime, speech, power actions, notch button, settings).
// - DayBookendsDemo: a small menu bar app to try everything without the notch app.

import PackageDescription

let package = Package(
    name: "DayBookends",
    defaultLocalization: "ko",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "DayBookendsCore", targets: ["DayBookendsCore"]),
        .library(name: "DayBookends", targets: ["DayBookends"]),
        .executable(name: "DayBookendsDemo", targets: ["DayBookendsDemo"]),
    ],
    targets: [
        .target(name: "DayBookendsCore"),
        .target(
            name: "DayBookends",
            dependencies: ["DayBookendsCore"],
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "DayBookendsDemo",
            dependencies: ["DayBookends"]
        ),
        .testTarget(
            name: "DayBookendsCoreTests",
            dependencies: ["DayBookendsCore"]
        ),
        .testTarget(
            name: "DayBookendsTests",
            dependencies: ["DayBookends"]
        ),
    ]
)
