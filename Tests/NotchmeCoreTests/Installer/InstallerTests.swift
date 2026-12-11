import Testing
import Foundation
@testable import NotchmeCore

struct InstallerTests {
    let home: URL

    init() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("notchme-installer-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    }

    func make(_ dir: String, file: String? = nil, text: String = "") throws -> URL {
        let d = home.appendingPathComponent(dir)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let f = d.appendingPathComponent(file ?? "x")
        if file != nil { try text.write(to: f, atomically: true, encoding: .utf8) }
        return f
    }

    func json(_ url: URL) throws -> NSDictionary {
        try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! NSDictionary
    }

    @Test func claudeKeepsUserHooksAndRoundTrips() throws {
        let user = #"{"model":"opus","hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"echo user"}]}]}}"#
        let file = try make(".claude", file: "settings.json", text: user)
        let original = try json(file)

        #expect(Installer.installAll(home: home)["claude"] == .installed)

        let hooks = try #require(json(file)["hooks"] as? [String: Any])
        #expect((hooks["PreToolUse"] as? [Any])?.count == 2)
        #expect(hooks["SessionEnd"] != nil)
        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(text.contains("--source claude --block"))
        #expect(!text.contains("--source claude --event"))
        #expect(FileManager.default.fileExists(atPath: file.path + ".notchme-backup"))

        #expect(Installer.installAll(home: home)["claude"] == .unchanged)

        #expect(Installer.uninstallAll(home: home)["claude"] == .removed)
        #expect(try json(file) == original)
    }

    @Test func invalidJSONIsRefusedAndUntouched() throws {
        let file = try make(".claude", file: "settings.json", text: "{ \"hooks\": // comment\n")

        guard case .failed = Installer.installAll(home: home)["claude"] else {
            Issue.record("expected .failed")
            return
        }

        #expect(try String(contentsOf: file, encoding: .utf8) == "{ \"hooks\": // comment\n")
    }

    @Test func codexFlagIsSetWithoutTouchingTheRest() throws {
        let toml = try make(".codex", file: "config.toml", text: "model = \"gpt\"\n\n[features]\nother = 1\n\n[tui]\nx = 2\n")

        #expect(Installer.installAll(home: home)["codex"] == .installed)

        let text = try String(contentsOf: toml, encoding: .utf8)
        #expect(text == "model = \"gpt\"\n\n[features]\nhooks = true\nother = 1\n\n[tui]\nx = 2\n")
        #expect(FileManager.default.fileExists(atPath: home.appendingPathComponent(".codex/hooks.json").path))
        #expect(Installer.installAll(home: home)["codex"] == .unchanged)
    }

    @Test func codexFeaturesHeaderWithCommentIsNotDuplicated() throws {
        let toml = try make(".codex", file: "config.toml", text: "[features]  # x\nother = 1\n")

        #expect(Installer.installAll(home: home)["codex"] == .installed)
        #expect(try String(contentsOf: toml, encoding: .utf8) == "[features]  # x\nhooks = true\nother = 1\n")
    }

    @Test func kimiBlockIsAddedAndRemoved() throws {
        let original = "default_model = \"k2\"\n\n[[hooks]]\nevent = \"Stop\"\ncommand = \"echo user\"\n"
        let toml = try make(".kimi-code", file: "config.toml", text: original)

        #expect(Installer.installAll(home: home)["kimi"] == .installed)

        let text = try String(contentsOf: toml, encoding: .utf8)
        #expect(text.hasPrefix(original))
        #expect(text.contains("--source kimi"))
        #expect(Installer.installAll(home: home)["kimi"] == .unchanged)

        #expect(Installer.uninstallAll(home: home)["kimi"] == .removed)
        #expect(try String(contentsOf: toml, encoding: .utf8) == original)
    }

    @Test func symlinkedConfigStaysASymlink() throws {
        let real = try make("dotfiles", file: "settings.json", text: "{}")
        let dir = try make(".claude").deletingLastPathComponent()
        let link = dir.appendingPathComponent("settings.json")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)

        #expect(Installer.installAll(home: home)["claude"] == .installed)

        #expect((try? FileManager.default.destinationOfSymbolicLink(atPath: link.path)) != nil)
        #expect(try String(contentsOf: real, encoding: .utf8).contains(Config.hookMarker))
    }
}
