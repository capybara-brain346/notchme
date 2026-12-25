import Testing
import Foundation
@testable import NotchmeCore

struct StatusLineTests {
    let home: URL
    let settings: URL
    let saved: URL

    init() throws {
        home = FileManager.default.temporaryDirectory.appendingPathComponent("notchme-statusline-\(UUID().uuidString)")
        settings = home.appendingPathComponent(".claude/settings.json")
        saved = home.appendingPathComponent(Config.statusLineFile)
        try FileManager.default.createDirectory(at: home.appendingPathComponent(".claude"), withIntermediateDirectories: true)
    }

    func set(_ statusLine: String) throws {
        try Data(#"{"model":"opus","statusLine":\#(statusLine)}"#.utf8).write(to: settings)
    }

    func statusLine(_ url: URL) throws -> NSDictionary? {
        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]

        return root["statusLine"] as? NSDictionary
    }

    @Test func wrapsRewrapsAndRestores() throws {
        try set(#"{"type":"command","command":"~/a.sh | cat","padding":2,"refreshInterval":5}"#)
        let first = try #require(try statusLine(settings))

        #expect(Installer.installAll(home: home)["claude"] == .installed)

        let wrapped = try #require(try statusLine(settings))
        #expect((wrapped["command"] as? String)?.contains(Config.statusLineMarker) == true)
        #expect(wrapped["padding"] as? Int == 2)
        #expect(wrapped["refreshInterval"] as? Int == 5)
        #expect(try statusLine(saved) == first)
        #expect(try FileManager.default.attributesOfItem(atPath: saved.path)[.posixPermissions] as? Int == 0o600)

        // Our own command is never saved as the original.
        #expect(Installer.installAll(home: home)["claude"] == .unchanged)
        #expect(try statusLine(saved) == first)

        // The user sets a new one later: it is wrapped, and it is the one that comes back.
        try set(#"{"type":"command","command":"b.sh"}"#)
        let second = try #require(try statusLine(settings))
        #expect(Installer.installAll(home: home)["claude"] == .installed)

        _ = Installer.uninstallAll(home: home)
        #expect(try statusLine(settings) == second)
    }

    @Test func withoutAStatusLineOursIsAddedAndRemoved() throws {
        // A save of an older install must not come back.
        try FileManager.default.createDirectory(at: saved.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"statusLine":{"type":"command","command":"old.sh"}}"#.utf8).write(to: saved)
        try Data("{}".utf8).write(to: settings)

        _ = Installer.installAll(home: home)
        #expect(try statusLine(settings) != nil)

        _ = Installer.uninstallAll(home: home)
        #expect(try statusLine(settings) == nil)
    }

    @Test func uninstallLeavesAStatusLineThatReplacedOurs() throws {
        try set(#"{"type":"command","command":"a.sh"}"#)
        _ = Installer.installAll(home: home)
        try set(#"{"type":"command","command":"mine.sh"}"#)

        _ = Installer.uninstallAll(home: home)
        #expect(try statusLine(settings)?["command"] as? String == "mine.sh")
    }

    @Test func aLostSaveComesBackFromTheBackup() throws {
        try set(#"{"type":"command","command":"a.sh"}"#)
        let original = try #require(try statusLine(settings))
        _ = Installer.installAll(home: home)

        // On install.
        try FileManager.default.removeItem(at: saved)
        #expect(Installer.installAll(home: home)["claude"] == .unchanged)
        #expect(try statusLine(saved) == original)

        // On uninstall.
        try Data("{".utf8).write(to: saved)
        _ = Installer.uninstallAll(home: home)
        #expect(try statusLine(settings) == original)
    }

    @Test func settingsStayWhenTheSaveFails() throws {
        try set(#"{"type":"command","command":"a.sh"}"#)
        // A file where the folder of the save must be.
        try Data().write(to: home.appendingPathComponent("Library"))

        #expect(throws: (any Error).self) { try StatusLine.apply(to: settings, home: home, install: true) }
        #expect(try statusLine(settings)?["command"] as? String == "a.sh")
    }
}
