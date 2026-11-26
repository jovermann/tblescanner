// swift-tools-version: 5.10
// Copyright (c) 2026 Johannes Overmann. Licensed under the Boost Software License 1.0.
import PackageDescription

let package = Package(
    name: "BLEScanner",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "BLEScanner", targets: ["BLEScanner"])],
    targets: [
        .executableTarget(name: "BLEScanner"),
        .testTarget(name: "BLEScannerTests", dependencies: ["BLEScanner"])
    ]
)
