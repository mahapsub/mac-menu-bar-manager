// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MenuBarManager",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "MenuBarManager",
            targets: ["MenuBarManager"]
        )
    ],
    targets: [
        .executableTarget(
            name: "MenuBarManager"
        )
    ]
)
