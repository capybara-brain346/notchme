// swift-tools-version: 5.9
import Foundation
import PackageDescription

// Without Xcode, SwiftPM at times builds the tests without this plugin path, and every @Test fails to compile.
let testingPlugins = "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing"
let testSettings: [SwiftSetting] = FileManager.default.fileExists(atPath: testingPlugins)
    ? [.unsafeFlags(["-plugin-path", testingPlugins])] : []

let package = Package(
    name: "Notchme",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "NotchmeCore", path: "Sources/NotchmeCore"),
        .executableTarget(name: "notch-hook", path: "Sources/notch-hook"),
        .executableTarget(name: "Notchme", dependencies: ["NotchmeCore"], path: "Sources/Notchme"),
        .testTarget(name: "NotchmeCoreTests", dependencies: ["NotchmeCore"], path: "Tests/NotchmeCoreTests",
                    resources: [.copy("Fixtures")],
                    swiftSettings: testSettings),
    ]
)
