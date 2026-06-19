// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "KeySwitch",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "KeySwitchCore",
            targets: ["KeySwitchCore"]
        ),
        .executable(
            name: "keyswitch",
            targets: ["KeySwitchApp"]
        )
    ],
    targets: [
        .target(
            name: "KeySwitchCore",
            path: "Sources/KeySwitchCore"
        ),
        .executableTarget(
            name: "KeySwitchApp",
            dependencies: ["KeySwitchCore"],
            path: "Sources/KeySwitchApp"
        ),
        .testTarget(
            name: "KeySwitchCoreTests",
            dependencies: ["KeySwitchCore"],
            path: "Tests/KeySwitchCoreTests"
        ),
        .testTarget(
            name: "KeySwitchAppTests",
            dependencies: ["KeySwitchApp"],
            path: "Tests/KeySwitchAppTests"
        )
    ]
)
