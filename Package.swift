// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WaveEQ",
    platforms: [.macOS("14.2")],
    products: [.executable(name: "WaveEQ", targets: ["WaveEQ"])],
    targets: [
        .target(name: "WaveEQCore"),
        .executableTarget(name: "WaveEQ", dependencies: ["WaveEQCore"]),
        .testTarget(name: "WaveEQCoreTests", dependencies: ["WaveEQCore"])
    ]
)
