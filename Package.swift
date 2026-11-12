// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AbsoluteTrackpad",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "AbsoluteTrackpad", targets: ["AbsoluteTrackpad"])],
    targets: [
        .target(name: "TrackpadCore"),
        .target(name: "MultitouchBridge", linkerSettings: [.linkedFramework("CoreFoundation")]),
        .executableTarget(name: "AbsoluteTrackpad", dependencies: ["TrackpadCore", "MultitouchBridge"]),
        .testTarget(name: "TrackpadCoreTests", dependencies: ["TrackpadCore"])
    ]
)
