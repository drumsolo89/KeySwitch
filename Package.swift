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
        ),
        .executable(
            name: "keyswitch-updater",
            targets: ["KeySwitchUpdater"]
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
        .executableTarget(
            name: "KeySwitchUpdater",
            dependencies: ["KeySwitchCore"],
            path: "Sources/KeySwitchUpdater"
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
