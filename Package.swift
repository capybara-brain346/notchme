// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Notchme",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/PostHog/posthog-ios.git", from: "4.0.0")
    ],
    targets: [
        .target(name: "NotchmeCore", path: "Sources/NotchmeCore"),
        .executableTarget(name: "notch-hook", path: "Sources/notch-hook"),
        .executableTarget(
            name: "Notchme",
            dependencies: ["NotchmeCore", .product(name: "PostHog", package: "posthog-ios")],
            path: "Sources/Notchme"
        ),
        .testTarget(name: "NotchmeCoreTests", dependencies: ["NotchmeCore"], path: "Tests/NotchmeCoreTests"),
    ]
)
