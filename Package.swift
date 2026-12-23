// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Notchme",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "NotchmeCore", path: "Sources/NotchmeCore"),
        .executableTarget(name: "notch-hook", path: "Sources/notch-hook"),
        .executableTarget(name: "Notchme", dependencies: ["NotchmeCore"], path: "Sources/Notchme"),
        .testTarget(name: "NotchmeCoreTests", dependencies: ["NotchmeCore"], path: "Tests/NotchmeCoreTests",
                    resources: [.copy("Fixtures")]),
    ]
)
