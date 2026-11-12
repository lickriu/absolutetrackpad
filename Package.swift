// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AbsoluteTrackpad",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "AbsoluteTrackpad", targets: ["AbsoluteTrackpad"]),
        .executable(name: "TrackpadGuard", targets: ["TrackpadGuard"])
    ],
    targets: [
        .target(name: "TrackpadCore"),
        .target(name: "MultitouchBridge", linkerSettings: [.linkedFramework("CoreFoundation")]),
        .executableTarget(name: "TrackpadGuard", linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreFoundation")]),
        .executableTarget(name: "AbsoluteTrackpad", dependencies: ["TrackpadCore", "MultitouchBridge"]),
        .testTarget(name: "TrackpadCoreTests", dependencies: ["TrackpadCore"]),
        .testTarget(name: "InputEngineTests", dependencies: ["AbsoluteTrackpad", "TrackpadCore", "MultitouchBridge"])
    ]
)
