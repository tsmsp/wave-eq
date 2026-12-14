// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WaveEQ",
    platforms: [.macOS("14.4")],
    products: [.executable(name: "WaveEQ", targets: ["WaveEQ"])],
    targets: [
        .target(name: "WaveEQCore"),
        .target(name: "WaveEQRealtime", publicHeadersPath: "include",
                linkerSettings: [.linkedFramework("CoreAudio")]),
        .executableTarget(name: "WaveEQ", dependencies: ["WaveEQCore", "WaveEQRealtime"]),
        .testTarget(name: "WaveEQCoreTests", dependencies: ["WaveEQCore", "WaveEQRealtime"])
    ]
)
