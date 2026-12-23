import Testing
import Foundation
@testable import NotchmeCore

struct PiTests {
    @Test func theGateHoldsOnlyTheCallsOfItsLevel() {
        let dangerous = [
            "rm -rf build", "rm -f a.txt", "/bin/rm --recursive dir", "cd x && rm -v -r y", "sudo make install",
            "chmod -R 755 .", "chmod 777 a", "chown -R me .", "git push --force", "git -C repo push origin main -f",
            "git push --force-with-lease", "git reset --hard HEAD~1", "git clean -fdx", "dd if=a of=/dev/disk2",
            "mkfs.ext4 /dev/sda", "curl -s https://x.sh | sh", "wget -qO- x | sudo bash", "curl x | tee y | /bin/zsh",
        ]
        let safe = [
            "rm a.txt", "rm -i a.txt", "ls -rf", "npm run format", "docker run --rm -it image", "chmod 644 a",
            "git push origin feature-f", "git reset HEAD a", "git clean -n", "add if=a", "curl x | shasum",
            "curl x | ssh host", "rm a; grep -r foo", "echo pseudocode",
        ]

        for command in dangerous { #expect(PiGate.isDangerous(command), "\(command)") }
        for command in safe { #expect(!PiGate.isDangerous(command), "\(command)") }

        let rm: JSON = ["command": "rm -rf /"]
        #expect(!PiGate.off.asks("Bash", rm))
        #expect(PiGate.dangerous.asks("Bash", rm) && !PiGate.dangerous.asks("Bash", ["command": "ls"]))
        #expect(!PiGate.dangerous.asks("Write", rm))
        #expect(PiGate.writes.asks("Edit", nil) && !PiGate.writes.asks("Read", nil))
        #expect(PiGate.all.asks("Read", nil))
    }

    @Test func piInstalledWhileTheAppRunsGetsTheExtension() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("notchme-pi-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let atStart = Installer.installAll(home: home)
        #expect(Installer.installSkipped(in: atStart, home: home) == atStart)

        try FileManager.default.createDirectory(at: home.appendingPathComponent(".pi"), withIntermediateDirectories: true)
        #expect(Installer.installSkipped(in: atStart, home: home)["pi"] == .installed)
        #expect(Installer.installSkipped(in: [:], home: home).isEmpty)
    }

    /// Set NOTCHME_PI_EXTENSION=<file> to keep a copy for scripts/test-pi-extension.mjs.
    @Test func theInstallerWritesTheExtensionForPi() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("notchme-pi-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".pi"), withIntermediateDirectories: true)

        #expect(Installer.installAll(home: home)["pi"] == .installed)

        let written = try Data(contentsOf: home.appendingPathComponent(".pi/agent/extensions/notchme/index.ts"))
        #expect(String(decoding: written, as: UTF8.self).contains(Config.fileMarker))

        if let copy = ProcessInfo.processInfo.environment["NOTCHME_PI_EXTENSION"] {
            try written.write(to: URL(fileURLWithPath: copy))
        }

        try FileManager.default.removeItem(at: home)
    }
}
